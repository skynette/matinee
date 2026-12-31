import MatineeCore
import SwiftUI

struct SettingsView: View {
    let model: LibraryModel
    let actions: LibraryActions
    @State private var removing: SourceSummary?
    @State private var key = ""
    @State private var replacing = false
    @State private var checking = false
    @State private var needsKey = false
    @Environment(\.dynamicTypeSize) private var type

    private func binding<T>(_ path: WritableKeyPath<AppSettings, T>) -> Binding<T> {
        Binding(get: { model.settings[keyPath: path] }, set: { value in
            var settings = model.settings
            settings[keyPath: path] = value
            actions.saveSettings(settings)
        })
    }

    var body: some View {
        Form {
            if let notice = model.notice {
                switch notice {
                case .duplicate, .message, .empty:
                    NoticeBar(notice: notice, actions: actions).listRowBackground(Color.ink)
                default: EmptyView()
                }
            }
            Section("Sources") {
                ForEach(model.sources) { source in sourceRow(source) }
                Button("Choose a folder", systemImage: "folder.badge.plus", action: actions.addFolder)
                if !model.sources.contains(where: { $0.id.raw == "photos" }) {
                    Button("Use my Photos videos", systemImage: "photo.on.rectangle", action: actions.usePhotos)
                }
                Button(model.isScanning ? "Scanning…" : "Rescan", systemImage: "arrow.clockwise") {
                    Task { await actions.rescan() }
                }.disabled(model.isScanning)
            }.listRowBackground(Color.surface)
            Section("Playback") {
                Toggle("Auto-play next", isOn: binding(\.autoPlayNext)).tint(.amber)
                language("Subtitle language", path: \.subtitleLanguage, fallback: "Off")
                language("Audio language", path: \.audioLanguage, fallback: "Original")
                preference("Subtitle size", path: \.subtitleScale) {
                    Text("Small").tag(Float(0.8))
                    Text("Medium").tag(Float(1))
                    Text("Large").tag(Float(1.4))
                    Text("Extra large").tag(Float(1.8))
                }
            }.listRowBackground(Color.surface)
            Section {
                if model.hasKey && !replacing {
                    Label("Key saved", systemImage: "lock.fill")
                    Button("Replace") { replacing = true }
                    Button("Remove", role: .destructive) { actions.removeKey() }
                } else {
                    SecureField("TMDB key or read access token", text: $key)
                        .autocorrectionDisabled()
                        #if os(iOS)
                        .textInputAutocapitalization(.never)
                        #endif
                    Button(checking ? "Checking…" : "Check") {
                        needsKey = key.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                        guard !needsKey else { return }
                        checking = true
                        Task {
                            let result = await actions.checkTMDBKey(key.trimmingCharacters(in: .whitespacesAndNewlines))
                            checking = false
                            if result == .valid { key = ""; replacing = false }
                        }
                    }.disabled(checking)
                    if needsKey { Text("Enter a key or read access token first.").foregroundStyle(Color.danger) }
                    if replacing { Button("Cancel") { replacing = false; key = "" } }
                }
                if model.keyCheck == .badKey { Text("TMDB didn't accept this key").foregroundStyle(Color.danger) }
                if model.keyCheck == .offline { Text("Couldn’t check the key. Try again when online.") }
            } header: { Text("TMDB").font(.headline) } footer: {
                Text("Optional. Only titles and years are sent to find posters and descriptions.")
            }.listRowBackground(Color.surface)
            Section {
                Button("Clear image cache", action: actions.clearImages)
                NavigationLink("About") { AboutView() }
            }.listRowBackground(Color.surface)
        }
        .formStyle(.grouped).scrollContentBackground(.hidden).background(Color.ink)
        .navigationTitle("Settings")
        .alert("Remove \(removing?.name ?? "source")?", isPresented: Binding(
            get: { removing != nil }, set: { if !$0 { removing = nil } }), presenting: removing) { source in
            Button("Remove", role: .destructive) { actions.removeSource(source.id) }
            Button("Cancel", role: .cancel) {}
        } message: { _ in Text("Your videos stay where they are.") }
    }

    private func preference<Value: Hashable, Options: View>(
        _ label: String, path: WritableKeyPath<AppSettings, Value>,
        @ViewBuilder options: () -> Options
    ) -> some View {
        let layout = type.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading)) : AnyLayout(HStackLayout())
        return layout {
            Text(label).font(.body).fixedSize(horizontal: false, vertical: true)
            if !type.isAccessibilitySize { Spacer() }
            Picker(label, selection: binding(path)) { options() }
                .pickerStyle(.menu).labelsHidden().accessibilityLabel(label)
        }
    }

    private func language(_ label: String, path: WritableKeyPath<AppSettings, String>, fallback: String) -> some View {
        preference(label, path: path) {
            Text(fallback).tag("")
            ForEach(Locale.LanguageCode.isoLanguageCodes.map(\.identifier).sorted(), id: \.self) { code in
                Text(Locale.current.localizedString(forLanguageCode: code) ?? code).tag(code)
            }
        }
    }

    private func sourceRow(_ source: SourceSummary) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(source.name).font(TypeScale.card)
                Spacer()
                Button(role: .destructive) { removing = source } label: {
                    Image(systemName: "trash").frame(width: 44, height: 44)
                }.buttonStyle(.borderless).accessibilityLabel("Remove \(source.name)")
            }
            Text("\(source.count) videos").font(TypeScale.small).foregroundStyle(Color.soft)
            switch source.state {
            case .available: Text("Available").font(TypeScale.small).foregroundStyle(Color.soft)
            case .missing:
                Text("Can't open '\(source.name)'.").foregroundStyle(Color.danger)
                Button("Reconnect") { actions.reconnect(source.id) }.frame(minHeight: 44)
            case .limited: Button("Choose more videos", action: actions.choosePhotos).frame(minHeight: 44)
            case .denied:
                Text("Photos access is off.")
                Button("Open Settings", action: actions.openSettings).frame(minHeight: 44)
            case .scanning: Text("Scanning…")
            }
        }.buttonStyle(.borderless).padding(.bottom, 8)
    }
}

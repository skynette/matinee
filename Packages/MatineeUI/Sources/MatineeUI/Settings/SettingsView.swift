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

    private func binding<T>(_ path: WritableKeyPath<AppSettings, T>) -> Binding<T> {
        Binding(get: { model.settings[keyPath: path] }, set: { value in
            var settings = model.settings
            settings[keyPath: path] = value
            actions.saveSettings(settings)
        })
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                if let notice = model.notice {
                    switch notice {
                    case .duplicate, .message:
                        NoticeBar(notice: notice, actions: actions)
                    default: EmptyView()
                    }
                }
                group("Sources") {
                    ForEach(model.sources) { source in sourceRow(source) }
                    sourceAction("Choose a folder", symbol: "folder.badge.plus", action: actions.addFolder)
                    if !model.sources.contains(where: { $0.id.raw == "photos" }) {
                        sourceAction("Use my Photos videos", symbol: "photo.on.rectangle", action: actions.usePhotos)
                    }
                    sourceAction(model.isScanning ? "Scanning…" : "Rescan", symbol: "arrow.clockwise") {
                        Task { await actions.rescan() }
                    }.disabled(model.isScanning)
                }
                group("Playback") {
                    Toggle("Auto-play next", isOn: binding(\.autoPlayNext)).tint(.amber).frame(minHeight: 44)
                    language("Subtitle language", path: \.subtitleLanguage, fallback: "Off")
                    language("Audio language", path: \.audioLanguage, fallback: "Original")
                    preference("Subtitle size", path: \.subtitleScale) {
                        Text("Small").tag(Float(0.8))
                        Text("Medium").tag(Float(1))
                        Text("Large").tag(Float(1.4))
                        Text("Extra large").tag(Float(1.8))
                    }
                }
                group("TMDB") {
                    if model.hasKey && !replacing {
                        Label("Key saved", systemImage: "lock.fill")
                        Button("Replace") { replacing = true }.frame(minHeight: 44)
                        Button("Remove", role: .destructive) { actions.removeKey() }.frame(minHeight: 44)
                    } else {
                        SecureField("TMDB key or read access token", text: $key)
                            .frame(minHeight: 44).autocorrectionDisabled()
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
                        }.frame(minHeight: 44).disabled(checking)
                        if needsKey { Text("Enter a key or read access token first.").foregroundStyle(Color.danger) }
                        if replacing { Button("Cancel") { replacing = false; key = "" }.frame(minHeight: 44) }
                    }
                    if model.keyCheck == .badKey { Text("TMDB didn't accept this key").foregroundStyle(Color.danger) }
                    if model.keyCheck == .offline { Text("Couldn’t check the key. Try again when online.") }
                    Text("Optional. Only titles and years are sent to find posters and descriptions.")
                        .font(TypeScale.small).foregroundStyle(Color.soft)
                }
                group("Storage and information") {
                    Button("Clear image cache", action: actions.clearImages).frame(minHeight: 44)
                    NavigationLink("About") { AboutView() }.frame(minHeight: 44)
                }
            }.padding(16)
        }
        .padding(.bottom, 1).background(Color.ink)
        .navigationTitle("Settings")
        .alert("Remove \(removing?.name ?? "source")?", isPresented: Binding(
            get: { removing != nil }, set: { if !$0 { removing = nil } }), presenting: removing) { source in
            Button("Remove", role: .destructive) { actions.removeSource(source.id) }
            Button("Cancel", role: .cancel) {}
        } message: { _ in Text("Your videos stay where they are.") }
    }

    private func group<Content: View>(_ name: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(name).font(TypeScale.heading).accessibilityAddTraits(.isHeader)
            VStack(alignment: .leading, spacing: 4, content: content)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(12).background(Color.surface, in: RoundedRectangle(cornerRadius: 14))
        }
    }

    private func preference<Value: Hashable, Options: View>(
        _ label: String, path: WritableKeyPath<AppSettings, Value>,
        @ViewBuilder options: () -> Options
    ) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(label).font(.body).fixedSize(horizontal: false, vertical: true)
            Picker(label, selection: binding(path)) { options() }
                .pickerStyle(.menu).labelsHidden()
                .frame(minHeight: 44)
        }.padding(.vertical, 4)
    }

    private func language(_ label: String, path: WritableKeyPath<AppSettings, String>, fallback: String) -> some View {
        let code = model.settings[keyPath: path]
        let value = code.isEmpty ? fallback : (Locale.current.localizedString(forLanguageCode: code) ?? code)
        return NavigationLink {
            LanguageChoices(label: label, fallback: fallback, selected: binding(path))
        } label: {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text(label).font(.body)
                    Text(value).font(TypeScale.body).foregroundStyle(Color.soft)
                }
                Spacer()
                Image(systemName: "chevron.right").font(.footnote).accessibilityHidden(true)
            }.frame(minHeight: 44).padding(.vertical, 8).contentShape(Rectangle())
        }.buttonStyle(.plain).accessibilityLabel(label).accessibilityValue(value)
    }

    private func sourceAction(_ name: String, symbol: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Label(name, systemImage: symbol)
                .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                .contentShape(Rectangle())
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
            if source.state != .scanning {
                Text(source.count == 1 ? "1 video" : "\(source.count) videos")
                    .font(TypeScale.body).foregroundStyle(Color.soft)
            }
            switch source.state {
            case .available:
                Text(source.count > 0 ? "Available" : "No videos found").font(TypeScale.body).foregroundStyle(Color.soft)
            case .empty, .noMatches, .providerLocation, .partial:
                Text(source.state.scanExplanation).font(TypeScale.body).fixedSize(horizontal: false, vertical: true)
                Button("Choose another folder", action: actions.addFolder).frame(minHeight: 44)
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

// Only build language names when this page opens. Source updates no longer
// recreate two complete language pickers on the main Settings page.
private struct LanguageChoices: View {
    let label: String
    let fallback: String
    @Binding var selected: String
    @Environment(\.dismiss) private var dismiss
    @State private var query = ""

    private struct Choice: Identifiable {
        let id: String
        let name: String
    }

    private static let choices: [Choice] = Locale.LanguageCode.isoLanguageCodes.map { language in
        let code = language.identifier
        return Choice(id: code, name: Locale.current.localizedString(forLanguageCode: code) ?? code)
    }.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }

    var body: some View {
        List {
            choice(Choice(id: "", name: fallback))
            ForEach(Self.choices.filter {
                query.isEmpty || $0.name.localizedCaseInsensitiveContains(query) || $0.id.localizedCaseInsensitiveContains(query)
            }) { choice($0) }
        }
        .scrollContentBackground(.hidden).background(Color.ink)
        .navigationTitle(label).searchable(text: $query, prompt: "Find a language")
    }

    private func choice(_ option: Choice) -> some View {
        Button {
            selected = option.id
            dismiss()
        } label: {
            HStack {
                Text(option.name)
                Spacer()
                if option.id == selected { Image(systemName: "checkmark").foregroundStyle(Color.amber) }
            }.frame(minHeight: 44).contentShape(Rectangle())
        }.accessibilityAddTraits(selected == option.id ? .isSelected : [])
            .listRowBackground(Color.surface)
    }
}

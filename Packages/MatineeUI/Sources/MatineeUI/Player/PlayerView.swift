import MatineeCore
import SwiftUI

struct FailureView: View {
    let error: PlaybackFailure
    let close: () -> Void
    let next: (() -> Void)?
    let rescan: () -> Void

    var body: some View {
        VStack(spacing: 12) {
            switch error {
            case .missing: Text("This video isn't there any more.")
            case .notDownloaded: Text("The download couldn’t finish. Check your connection and try again.")
            case .unreadable: Text("\(Brand.name) can't play this file.")
            }
            HStack {
                Button("Close", action: close)
                if error == .missing { Button("Rescan") { rescan(); close() } }
                if let next { Button("Next episode", action: next) }
            }.buttonStyle(.bordered).controlSize(.large)
        }.multilineTextAlignment(.center).padding(24)
    }
}

struct NextEpisodeCard: View {
    let episode: Episode
    let model: PlayerModel
    var body: some View {
        VStack(alignment: .leading) {
            Text(episode.code + " · " + (episode.title ?? "Next episode")).font(TypeScale.card)
            Button(model.countdown.map { "Next episode in \($0)" } ?? "Next episode") { model.advance() }
                .frame(minHeight: 44).accessibilityIdentifier("next.countdown")
            Button("Watch credits") { model.watchCredits() }.frame(minHeight: 44)
        }.padding(16).background(Color.surface, in: RoundedRectangle(cornerRadius: 16))
    }
}

struct PlayerView: View {
    @Bindable var model: PlayerModel
    let title: Title
    let episode: Episode?
    let host: PlayerHost
    let close: () -> Void
    let rescan: () -> Void
    @ReducedMotion private var reduced: Bool
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver
    @State private var controlHeight: CGFloat = 88
    @State private var cardHeight: CGFloat = 0
    @State private var viewportWidth: CGFloat = 0
    @State private var fill = false
    @State private var volume = 1.0
    @State private var dragBase: Double?
    @State private var adjustment: String?
    @State private var ripple: CGPoint = .zero
    private var next: Episode? { episode.flatMap { UpNext.next(after: $0.id, in: title) } }

    var body: some View {
        ZStack {
            if case .failed(let error) = model.snapshot.state {
                FailureView(error: error, close: close, next: next == nil ? nil : { model.advance() }, rescan: rescan)
            } else {
                // Native captions are drawn inside the video. Reserve the actual
                // controls' footprint only while they can cover a subtitle.
                GeometryReader { geometry in
                    let protect = model.voiceOver || model.snapshot.selectedSubtitle != nil
                    let bar = model.controls ? controlHeight : 0
                    let card = model.offerNext ? cardHeight : 0
                    let inset = max(bar, card)
                    host.makeSurface(model.engine)
                        .padding(.top, model.voiceOver ? 62 : 0)
                        .padding(.bottom, protect && inset > 0 ? inset + geometry.safeAreaInsets.bottom + 8 : 0)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .ignoresSafeArea()
                }.allowsHitTesting(false)
                interaction.ignoresSafeArea()
                if model.spinner { ProgressView().tint(.white).allowsHitTesting(false) }
                if model.controls {
                    controls.transition(.opacity)
                }
                if let adjustment {
                    Text(adjustment).padding(12).background(Color.surface, in: Capsule()).allowsHitTesting(false)
                }
                if model.offerNext, let next {
                    NextEpisodeCard(episode: next, model: model).padding(16)
                        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { cardHeight = $0 }
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
                }
            }
        }
        .animation(Motion.fade, value: model.controls)
        .onChange(of: voiceOver, initial: true) { _, value in
            #if DEBUG
            model.voiceOver = value || ProcessInfo.processInfo.arguments.contains("-voice-over")
            #else
            model.voiceOver = value
            #endif
        }
        .overlay {
            if model.isPickingSubtitle {
                ProgressView("Opening Files…").padding(20).background(Color.surface, in: RoundedRectangle(cornerRadius: 16))
            }
        }
        .sheet(isPresented: Binding(get: { model.isPickingSubtitle }, set: { presented in
            if !presented { model.completeSubtitlePick(nil) }
        })) {
            if let picker = host.subtitlePicker { picker(model.completeSubtitlePick) }
        }
        .sheet(item: $model.sheet, onDismiss: model.sheetDidDismiss) { sheet in
            VStack {
                Button("Done") { model.sheet = nil }.frame(minWidth: 64, minHeight: 44)
                    .frame(maxWidth: .infinity, alignment: .trailing)
                switch sheet {
                case .speed: SpeedSheet(model: model)
                case .tracks: TracksSheet(model: model, host: host)
                }
            }.padding(.horizontal, 12).presentationCornerRadius(24).presentationBackground(Color.surface)
        }
    }

    private var interaction: some View {
        GeometryReader { geo in
            Color.clear.contentShape(Rectangle())
                .onTapGesture(count: 2) { point in
                    let x = point.x / max(1, geo.size.width)
                    guard x < 1/3 || x > 2/3 else { model.toggleControls(); return }
                    ripple = point
                    host.haptic(.seek)
                    model.skip(x < 0.5 ? -10 : 10)
                }
                .onTapGesture { model.toggleControls() }
                .gesture(DragGesture(minimumDistance: 14).onChanged { value in
                    guard abs(value.translation.height) > abs(value.translation.width) else { return }
                    let left = value.startLocation.x < geo.size.width/2
                    let initial = dragBase ?? (left ? host.brightness.wrappedValue : volume)
                    dragBase = initial
                    let level = min(1, max(0, initial - value.translation.height / max(1, geo.size.height)))
                    if left { host.brightness.wrappedValue = level }
                    else { volume = level; model.engine.setVolume(level) }
                    adjustment = (left ? "Brightness " : "Volume ") + "\(Int(level*100))%"
                }.onEnded { _ in dragBase = nil; adjustment = nil })
                .simultaneousGesture(MagnifyGesture().onEnded { value in
                    let next = value.magnification > 1
                    if next != fill { fill = next; host.haptic(.fit); model.engine.setFill(next) }
                })
                .accessibilityHidden(true)
            if model.seekAmount != 0 {
                Text(model.seekAmount > 0 ? "+\(model.seekAmount)" : "−\(-model.seekAmount)")
                    .font(.title.bold()).frame(width: 112, height: 112)
                    .background(.white.opacity(0.18), in: Circle())
                    .position(ripple).allowsHitTesting(false)
                    .transition(reduced ? .opacity : .scale.combined(with: .opacity))
            }
        }.animation(Motion.fade, value: model.seekAmount)
    }

    private func icon(_ symbol: String, _ name: String, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol).foregroundStyle(Color.paper)
                .frame(minWidth: 48, minHeight: 48).contentShape(Rectangle())
                .background(Color.ink.opacity(0.82), in: Circle())
        }.accessibilityLabel(name)
    }

    private func transition(_ sign: CGFloat) -> AnyTransition {
        reduced ? .opacity : .opacity.combined(with: .offset(y: sign * 8))
    }

    private var controls: some View {
        ZStack {
            LinearGradient(colors: [.black.opacity(0.7), .clear, .black.opacity(0.7)],
                           startPoint: .top, endPoint: .bottom).opacity(model.voiceOver ? 0 : 1).ignoresSafeArea().allowsHitTesting(false)
            VStack(spacing: 0) {
                HStack {
                    icon("xmark", "Close", close)
                    Text(title.name + (episode.map { " · " + $0.code } ?? ""))
                        .font(TypeScale.card).fixedSize(horizontal: false, vertical: true)
                        .padding(6).background(Color.ink, in: RoundedRectangle(cornerRadius: 8))
                        .accessibilityIdentifier("player.title")
                    Spacer()
                    if model.snapshot.canPictureInPicture {
                        icon("pip.enter", "Picture in Picture") { model.engine.startPictureInPicture() }
                    }
                }.transition(transition(-1))
                Spacer()
                HStack(spacing: 32) {
                    icon("gobackward.10", "Back 10 seconds") { model.skip(-10) }
                    let playing = model.snapshot.state == .playing
                    icon(playing ? "pause.fill" : "play.fill", playing ? "Pause" : "Play") { model.togglePlayback() }
                        .accessibilityIdentifier(playing ? "Pause" : "player.play")
                    icon("goforward.10", "Forward 10 seconds") { model.skip(10) }
                }.font(.largeTitle)
                Spacer()
                VStack(spacing: 0) {
                    Scrubber(model: model)
                    ScrollView(.horizontal) {
                        HStack(spacing: 12) {
                            Button { model.sheet = .speed } label: {
                                Label("Speed", systemImage: "speedometer").frame(minWidth: 44, minHeight: 44)
                            }.accessibilityLabel("Speed")
                            Spacer()
                            Button { model.sheet = .tracks } label: {
                                Label("Audio & subtitles", systemImage: "captions.bubble")
                                    .frame(minWidth: 44, minHeight: 44)
                            }.accessibilityLabel("Audio & subtitles")
                            Spacer()
                            if next != nil {
                                Button { model.advance() } label: {
                                    Label("Next episode", systemImage: "forward.end.fill").frame(minWidth: 44, minHeight: 44)
                                }.accessibilityLabel("Next episode")
                            }
                        }
                        .font(TypeScale.card)
                        .foregroundStyle(Color.paper)
                        .padding(.horizontal, 8)
                        .frame(minWidth: max(0, viewportWidth - 32))
                    }
                    .scrollIndicators(.hidden).scrollBounceBehavior(.basedOnSize, axes: .horizontal)
                    .fixedSize(horizontal: false, vertical: true)
                    .background(Color.ink, in: RoundedRectangle(cornerRadius: 12))
                }
                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { controlHeight = $0 }
                .transition(transition(1))
            }.padding(.horizontal, 16)
                .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { viewportWidth = $0 }
        }
    }
}

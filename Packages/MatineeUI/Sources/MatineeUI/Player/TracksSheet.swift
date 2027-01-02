import MatineeCore
import SwiftUI

struct TracksSheet: View {
    let model: PlayerModel
    let host: PlayerHost
    @Environment(\.dynamicTypeSize) private var type

    private func row(_ name: String, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack {
                Text(name).multilineTextAlignment(.leading)
                Spacer()
                if selected { Image(systemName: "checkmark").foregroundStyle(Color.amber) }
            }.frame(minHeight: 44).contentShape(Rectangle())
        }.buttonStyle(.plain).accessibilityLabel(name).accessibilityAddTraits(selected ? .isSelected : [])
    }

    var body: some View {
        let layout = type.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: 24)) :
            AnyLayout(HStackLayout(alignment: .top, spacing: 24))
        ScrollView {
            layout {
                VStack(alignment: .leading) {
                    Text("Audio").font(TypeScale.heading)
                    ForEach(model.snapshot.audio) { track in
                        row(track.name, selected: model.snapshot.selectedAudio == track.id) { model.engine.selectAudio(track.id) }
                    }
                }.frame(maxWidth: .infinity, alignment: .leading)
                VStack(alignment: .leading) {
                    Text("Subtitles").font(TypeScale.heading)
                    row("Off", selected: model.snapshot.selectedSubtitle == nil) { model.engine.selectSubtitle(nil) }
                    ForEach(model.snapshot.subtitles) { track in
                        row(track.name, selected: model.snapshot.selectedSubtitle == track.id) { model.engine.selectSubtitle(track.id) }
                    }
                    if host.subtitlePicker != nil {
                        row("Add a subtitle file…", selected: false, action: model.requestSubtitleFile)
                    }
                }.frame(maxWidth: .infinity, alignment: .leading)
            }.padding(24)
        }
    }
}

struct SpeedSheet: View {
    let model: PlayerModel
    var body: some View {
        ScrollView {
            ForEach([0.5, 0.75, 1, 1.25, 1.5, 2] as [Float], id: \.self) { rate in
                let selected = abs(model.snapshot.rate - rate) < 0.005
                Button {
                    model.engine.setRate(rate)
                    model.sheet = nil
                } label: {
                    HStack {
                        Text("\(rate.formatted())×")
                        if selected { Image(systemName: "checkmark") }
                    }.frame(minWidth: 100, minHeight: 44)
                }
                .accessibilityIdentifier("rate.\(rate)")
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
        }.padding(16)
    }
}

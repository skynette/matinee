import MatineeCore
import SwiftUI

struct ProgressBar: View {
    let fraction: Double
    @ReducedMotion private var reduced: Bool
    var body: some View {
        GeometryReader { geo in
            Color.white.opacity(0.25)
                .overlay(alignment: .leading) {
                    Color.amber.frame(width: geo.size.width * fraction)
                        .animation(reduced ? nil : Motion.spring, value: fraction)
                }
        }.frame(height: 3).clipShape(Capsule()).accessibilityHidden(true)
    }
}

struct MainButton: View {
    let title: String
    var icon = "play.fill"
    var secondary = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Label(title, systemImage: icon)
                .font(.headline).multilineTextAlignment(.center)
                .padding(.vertical, 8)
                .frame(maxWidth: .infinity, minHeight: 48)
                .padding(.horizontal, 8)
                .foregroundStyle(secondary ? Color.paper : .ink)
                .background(secondary ? Color.raised : .paper, in: RoundedRectangle(cornerRadius: 10))
        }.buttonStyle(CardPress())
    }
}

struct Chip: View {
    let name: String
    let selected: Bool
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            Text(name).font(TypeScale.card).padding(.vertical, 8).padding(.horizontal, 16)
                .foregroundStyle(selected ? Color.ink : .paper)
                .background(selected ? Color.paper : .raised, in: Capsule())
                .overlay(Capsule().stroke(Color.soft, lineWidth: 1))
                .frame(minHeight: 44).contentShape(Rectangle())
        }.buttonStyle(CardPress()).accessibilityAddTraits(selected ? .isSelected : [])
    }
}

extension SourceSummary.State {
    var scanExplanation: String {
        switch self {
        case .partial: "Some items couldn’t be read. Rescan or choose the folder containing the videos directly."
        case .providerLocation: "No videos were visible here. Files may show app folders separately. Choose the folder containing your videos directly."
        case .noMatches: "No matching videos. Check the file type and size, or choose another folder."
        case .empty: "No videos found in this folder."
        default: ""
        }
    }
}

struct NoticeBar: View {
    @Environment(\.dynamicTypeSize) private var type
    let notice: Notice
    let actions: LibraryActions
    var body: some View {
        let layout = type.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading)) : AnyLayout(HStackLayout())
        layout {
            switch notice {
            case .unavailable(let id, let name):
                Text("Can't open '\(name)'.")
                Button("Reconnect") { actions.reconnect(id) }
            case .empty(let name):
                Text("No videos in '\(name)'.")
                Button("Choose another folder", action: actions.addFolder)
            case .scanIssue(_, let name, let state):
                VStack(alignment: .leading, spacing: 8) {
                    Text(name).font(TypeScale.card)
                    Text(state.scanExplanation).fixedSize(horizontal: false, vertical: true)
                    Button("Choose another folder", action: actions.addFolder)
                }
            case .photosOff:
                Text("Photos access is off.")
                Button("Open Settings", action: actions.openSettings)
            case .duplicate: Text("That folder is already here.")
            case .message(let text): Text(text)
            }
        }.font(TypeScale.body).buttonStyle(.bordered).controlSize(.large).tint(.paper)
            .padding(12).background(Color.surface, in: RoundedRectangle(cornerRadius: 10)).padding(.horizontal, 16)
    }
}

extension Title {
    var facts: String {
        var parts = [String]()
        if let year { parts.append(String(year)) }
        switch content {
        case .show(let seasons): parts.append(seasons.count == 1 ? "1 season" : "\(seasons.count) seasons")
        case .movie(let file), .clip(let file):
            if let duration = file.duration {
                let m = Int(duration/60)
                parts.append(m >= 60 ? "\(m/60)h \(m%60)m" : "\(max(m, 1)) min")
            }
        }
        if let genre = genres.first { parts.append(genre) }
        return parts.joined(separator: "  ·  ")
    }
}

import MatineeCore
import SwiftUI

struct DemoArtwork: ArtworkProviding {
    func image(for request: ArtworkRequest) async -> Image? { nil }
}

enum DemoLibrary {
    static let names = ["Night Harbor", "Café Nord", "Dust & Signal", "The Long Field", "Glass Orbit",
                        "Salt Lines", "Opal Crossing", "Last Ferry Home", "Velvet Shadows", "Brightwater", "High Divide"]
    static let source = SourceID(raw: "demo")

    @MainActor static func make() -> LibraryModel {
        let now = Date()
        var files: [MediaFile] = []
        var history = WatchHistory()
        for (index, name) in names.enumerated() {
            for n in 1...(index < 3 ? 12 : 1) {
                let season = n > 6 ? 2 : 1
                let code = index < 3 ? ".S0\(season)E0\((n - 1) % 6 + 1)" : ""
                let length = Double(index < 3 ? 2700 : 6120) + Double(index * 60)
                let file = MediaFile(source: source, relativePath: "\(name).\(2025 - index % 5)\(code).mkv",
                                     size: 200_000_000, added: now.addingTimeInterval(-Double(index) * 86400), duration: length)
                files.append(file)
                if index == 0, n < 4 { history.markWatched(file.id, at: now.addingTimeInterval(-2000)) }
                if (index == 0 && n == 4) || ([1, 3, 4].contains(index) && n == 1) {
                    history.note(file.id, position: length * [0.6, 0.22, 0, 0.45, 0.74][index],
                                 duration: length, at: now.addingTimeInterval(-Double(index) * 360))
                }
            }
        }
        for i in 1...3 {
            files.append(MediaFile(source: SourceID(raw: "photos"), origin: .photos, relativePath: "\(i)",
                                   size: 1_000_000, added: now.addingTimeInterval(-Double(i) * 86400), duration: 48))
        }
        var library = LibraryBuilder.build(files: files)
        let episodes = ["Low Tide", "The Lamp Pt 2", "Windward", "Slack Water", "Soundings", "The Return",
                        "Crossing", "Red Sky", "The Empty Pier", "The Signal", "Flood Tide", "First Light"]
        let stories = [
            "When the lighthouse goes dark, a ferry captain returns home. A stranded passenger knows why her brother vanished.",
            "A roadside café opens only after midnight, bringing strangers together under the northern lights.",
            "A radio operator hears a familiar voice broadcasting from an abandoned outpost beyond the dunes.",
            "Two sisters follow a trail of handwritten notes across the fields of their childhood home."
        ]
        let summaries = [
            "An unlit beacon leaves a night ferry stranded in the fog.",
            "A forgotten logbook puts the captain on a new course.",
            "The crew follows a strange signal into a summer storm.",
            "A diver finds a photograph beneath the pier.",
            "Old friends compare two very different charts of the bay.",
            "A boat missing for years sails back into the harbour.",
            "A stranger boards the first ferry of the season.",
            "The captain turns back when a distress flare lights the sky.",
            "A witness comes forward as the tide turns.",
            "Three notes on the radio lead the crew to an empty cove.",
            "The islanders gather on the quay as the water rises.",
            "At sunrise the captain must decide who to trust."
        ]
        for i in library.titles.indices {
            guard let index = names.firstIndex(of: library.titles[i].name) else { continue }
            library.titles[i].genres = [index % 2 == 0 ? "Mystery" : "Drama"]
            library.titles[i].overview = stories[index % stories.count]
            if case .show(var seasons) = library.titles[i].content {
                for s in seasons.indices {
                    for e in seasons[s].episodes.indices {
                        seasons[s].episodes[e].title = episodes[s * 6 + e]
                        seasons[s].episodes[e].overview = summaries[s * 6 + e]
                    }
                }
                library.titles[i].content = .show(seasons)
            }
        }
        let model = LibraryModel(library: library, history: history)
        model.sources = [SourceSummary(id: source, name: "Movies", count: files.count - 3, state: .available),
                         SourceSummary(id: SourceID(raw: "photos"), name: "Photos", count: 3, state: .available)]
        return model
    }
}

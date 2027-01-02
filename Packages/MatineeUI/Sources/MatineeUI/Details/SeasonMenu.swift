import MatineeCore
import SwiftUI

struct SeasonMenu: View {
    let seasons: [Season]
    @Binding var selection: Int
    var body: some View {
        Menu {
            Picker("Season", selection: $selection) {
                ForEach(seasons) { season in Text(season.label).tag(season.number) }
            }
        } label: {
            HStack {
                Text(seasons.first { $0.number == selection }?.label ?? "Season")
                Image(systemName: "chevron.down")
            }.font(TypeScale.heading).frame(minHeight: 44)
        }.accessibilityLabel("Choose season").accessibilityIdentifier("season")
            .accessibilityValue(seasons.first { $0.number == selection }?.label ?? "Season")
    }
}

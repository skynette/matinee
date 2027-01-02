import SwiftUI

struct AboutView: View {
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                MatineeMark().frame(width: 56)
                Text(Brand.name).font(TypeScale.hero)
                Text("The app is released under the MIT License.")
                Text("Video playback uses VLCKit by VideoLAN, an unmodified dynamic framework licensed under LGPL 2.1 or later.")
                if let url = URL(string: "https://github.com/videolan/vlckit/tree/4.0.0-b1") {
                    Link("VLCKit 4.0.0-b1 source", destination: url).underline().frame(minHeight: 44)
                }
                NavigationLink {
                    ScrollView { Text(lgpl).textSelection(.enabled).padding(16) }
                        .navigationTitle("LGPL 2.1")
                } label: {
                    Text("GNU Lesser General Public License").frame(minHeight: 44)
                }
                Text("This product uses the TMDB API but is not endorsed or certified by TMDB.")
            }.font(TypeScale.body).padding(16)
        }.background(Color.ink).navigationTitle("About")
    }
}

import SwiftUI

struct WelcomeView: View {
    let model: LibraryModel
    let actions: LibraryActions
    var body: some View {
        ScrollView {
            VStack(spacing: 24) {
                MatineeMark().frame(width: 72).padding(.top, 60)
                Text(Brand.name).font(TypeScale.hero)
                Text("Watch the videos you already have, right where they are.")
                    .font(.title2.bold()).multilineTextAlignment(.center)
                VStack(spacing: 12) {
                    MainButton(title: "Choose a folder", icon: "folder", action: actions.addFolder)
                    MainButton(title: "Use my Photos videos", icon: "photo.on.rectangle", secondary: true,
                               action: actions.usePhotos)
                    Text("Nothing is copied or uploaded.").font(TypeScale.small).foregroundStyle(Color.soft)
                }.padding(.top, 24)
                if let notice = model.notice { NoticeBar(notice: notice, actions: actions) }
            }.padding(24)
        }.scrollBounceBehavior(.basedOnSize).defaultScrollAnchor(.center, for: .alignment)
    }
}

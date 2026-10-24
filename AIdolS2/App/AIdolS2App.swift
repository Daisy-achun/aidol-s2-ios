import SwiftUI

@main
struct AIdolS2App: App {
    @StateObject private var model = AppModel()

    init() {
        OutfitFont.register()
        Theme.installChrome()
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(model)
                .tint(Theme.brown)
        }
    }
}

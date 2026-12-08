import SwiftUI

@main
@MainActor
struct ModelHubApp: App {
    @StateObject private var store = ModelStore()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(store)
                .tint(Theme.accent)
                .preferredColorScheme(.dark)
        }
    }
}

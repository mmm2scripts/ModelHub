import SwiftUI

@main
@MainActor
struct ModelHubApp: App {
    @StateObject private var store = ModelStore()
    @StateObject private var workspace = WorkspaceState()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(store)
                .environmentObject(workspace)
                .tint(Theme.accent)
                .preferredColorScheme(.dark)
        }
    }
}

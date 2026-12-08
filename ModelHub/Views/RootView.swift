import SwiftUI

enum AppSection: String, CaseIterable, Identifiable {
    case home = "Home"
    case models = "Models"
    case rankings = "Rankings"
    case playground = "Playground"
    case settings = "API Keys & Settings"

    var id: String { rawValue }
    var icon: String {
        switch self {
        case .home: return "house.fill"
        case .models: return "square.stack.3d.up.fill"
        case .rankings: return "chart.bar.fill"
        case .playground: return "play.fill"
        case .settings: return "key.fill"
        }
    }
}

struct RootView: View {
    @EnvironmentObject var store: ModelStore
    @State private var selection: AppSection? = .home

    var body: some View {
        NavigationSplitView {
            List(AppSection.allCases, selection: $selection) { s in
                Label(s.rawValue, systemImage: s.icon)
            }
            .navigationTitle("ModelHub")
        } detail: {
            NavigationStack {
                Group {
                    switch selection ?? .home {
                    case .home: HomeView()
                    case .models: ModelListView()
                    case .rankings: RankingsView()
                    case .playground: PlaygroundView()
                    case .settings: SettingsView()
                    }
                }
                .navigationDestination(for: AIModel.self) { ModelDetailView(model: $0) }
            }
            .id(selection)
        }
        .task { if store.models.isEmpty { await store.refresh() } }
    }
}

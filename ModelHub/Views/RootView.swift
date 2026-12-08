import SwiftUI

enum AppSection: String, CaseIterable, Identifiable {
    case home = "Home"
    case models = "Models"
    case rankings = "Rankings"
    case coding = "Coding"
    case playground = "Playground"
    case apiKeys = "API Keys"
    case settings = "Settings"

    var id: String { rawValue }
    var icon: String {
        switch self {
        case .home: return "house.fill"
        case .models: return "square.stack.3d.up"
        case .rankings: return "chart.bar.xaxis"
        case .coding: return "chevron.left.forwardslash.chevron.right"
        case .playground: return "play"
        case .apiKeys: return "key"
        case .settings: return "gearshape"
        }
    }
}

@MainActor
struct RootView: View {
    @EnvironmentObject var store: ModelStore
    @State private var selection: AppSection = .home
    @State private var compactSelection: AppSection? = .home

    var body: some View {
        GeometryReader { geometry in
            if geometry.size.width >= 850 {
                HStack(spacing: 0) {
                    sidebar
                        .frame(width: 166)
                    Rectangle().fill(Theme.line).frame(width: 1)
                    if selection == .home || selection == .models {
                        HubDashboard(showWorkspace: geometry.size.width >= 1000, showRankings: selection == .home, openSection: { selection = $0 })
                            .padding(12)
                    } else {
                        NavigationStack {
                            screen(selection)
                                .navigationDestination(for: AIModel.self) { ModelDetailView(model: $0) }
                        }
                        .id(selection)
                    }
                }
                .background(Theme.canvas)
            } else {
                NavigationSplitView {
                    List(AppSection.allCases, selection: $compactSelection) { section in
                        NavigationLink(value: section) {
                            Label(section.rawValue, systemImage: section.icon)
                        }
                    }
                    .navigationTitle("ModelHub")
                } detail: {
                    NavigationStack {
                        screen(compactSelection ?? .home)
                            .navigationDestination(for: AIModel.self) { ModelDetailView(model: $0) }
                    }
                    .id(compactSelection)
                }
            }
        }
        .background(Theme.canvas.ignoresSafeArea())
        .task { if store.models.isEmpty && !store.isLoading { await store.refresh() } }
    }

    private var sidebar: some View {
        VStack(alignment: .leading, spacing: 20) {
            HStack(spacing: 7) {
                HubLogo(size: 32)
                VStack(alignment: .leading, spacing: 2) {
                    (Text("Model").foregroundColor(.white) + Text("Hub").foregroundColor(Theme.accent))
                        .font(.title3.bold())
                    Text("Free AI Model Directory")
                        .font(.system(size: 8, weight: .medium))
                        .foregroundStyle(.secondary)
                }
            }
            .padding(.top, 10)
            VStack(spacing: 6) {
                ForEach(AppSection.allCases) { section in
                    Button { selection = section } label: {
                        HStack(spacing: 10) {
                            Image(systemName: section.icon).frame(width: 19)
                            Text(section.rawValue).font(.subheadline.weight(.medium))
                            Spacer(minLength: 0)
                            if section == .coding {
                                Text("NEW").font(.system(size: 8, weight: .bold))
                                    .padding(4)
                                    .background(Theme.accent, in: Capsule())
                            }
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 11)
                        .foregroundStyle(.white)
                        .background {
                            if selection == section {
                                RoundedRectangle(cornerRadius: 9).fill(Theme.redGradient)
                                    .overlay(RoundedRectangle(cornerRadius: 9).strokeBorder(Theme.accent.opacity(0.8)))
                            }
                        }
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(selection == section ? .isSelected : [])
                }
            }
            Spacer(minLength: 0)
            VStack(spacing: 10) {
                HubLogo(size: 49)
                Text("Discover Free\nAI Models")
                    .font(.headline)
                    .multilineTextAlignment(.center)
                Text("OpenRouter & Groq\nText · Image · Code")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
            .padding(12)
            .frame(maxWidth: .infinity)
            .background(LinearGradient(colors: [Theme.accent.opacity(0.23), Theme.canvas, Theme.accent.opacity(0.12)], startPoint: .topLeading, endPoint: .bottomTrailing), in: RoundedRectangle(cornerRadius: 13))
            .overlay(RoundedRectangle(cornerRadius: 13).strokeBorder(Theme.accent.opacity(0.7)))
            .padding(.bottom, 8)
        }
        .padding(10)
        .background(Theme.canvas)
    }

    @ViewBuilder private func screen(_ section: AppSection) -> some View {
        switch section {
        case .home: HomeView()
        case .models: ModelListView()
        case .rankings: RankingsView()
        case .coding: CodingWorkspaceView().padding(14).navigationTitle("Coding Workspace")
        case .playground: PlaygroundView()
        case .apiKeys, .settings: SettingsView()
        }
    }
}

import SwiftUI

struct HomeView: View {
    @EnvironmentObject var store: ModelStore

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                HStack(spacing: 12) {
                    StatCard(title: "Free models", value: "\(store.models.filter { $0.isFree }.count)", icon: "sparkles")
                    StatCard(title: "OpenRouter", value: "\(count(.openRouter))", icon: Provider.openRouter.systemImage)
                    StatCard(title: "Groq", value: "\(count(.groq))", icon: Provider.groq.systemImage)
                    StatCard(title: "Z.ai", value: "\(count(.zai))", icon: Provider.zai.systemImage)
                }
                HStack(spacing: 12) {
                    StatCard(title: "Text", value: "\(count(.text))", icon: Capability.text.systemImage)
                    StatCard(title: "Image gen", value: "\(count(.imageGen))", icon: Capability.imageGen.systemImage)
                    StatCard(title: "Code", value: "\(count(.code))", icon: Capability.code.systemImage)
                }

                ForEach(Provider.allCases) { p in
                    if let e = store.errors[p] { ErrorBanner(provider: p, message: e) }
                }

                Text("Top rankings").font(.title3.bold())
                ForEach(Array(store.ranked().prefix(5).enumerated()), id: \.element.id) { item in
                    NavigationLink(value: item.element) {
                        ModelRow(model: item.element, rank: item.offset + 1)
                    }
                    .buttonStyle(.plain)
                    Divider()
                }
            }
            .padding()
        }
        .navigationTitle("Home")
        .overlay { if store.isLoading && store.models.isEmpty { ProgressView("Loading models…") } }
        .refreshable { await store.refresh() }
    }

    private func count(_ p: Provider) -> Int { store.models.filter { $0.isFree && $0.provider == p }.count }
    private func count(_ c: Capability) -> Int { store.models.filter { $0.isFree && $0.capabilities.contains(c) }.count }
}

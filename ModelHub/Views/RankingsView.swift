import SwiftUI

struct RankingsView: View {
    @EnvironmentObject var store: ModelStore
    @State private var category: Capability?

    var body: some View {
        List {
            Section {
                Picker("Category", selection: $category) {
                    Text("Overall").tag(Capability?.none)
                    ForEach(Capability.allCases) { Text($0.rawValue).tag(Capability?.some($0)) }
                }
                .pickerStyle(.menu)
                Text("Scores (0–10) are a heuristic based on model size, context window, recency and capabilities. See Ranker.swift.")
                    .font(.caption).foregroundStyle(.secondary)
            }
            Section("Best free models") {
                ForEach(Array(store.ranked(category).prefix(50).enumerated()), id: \.element.id) { item in
                    NavigationLink(value: item.element) {
                        ModelRow(model: item.element, rank: item.offset + 1)
                    }
                }
            }
        }
        .navigationTitle("Rankings")
        .refreshable { await store.refresh() }
    }
}

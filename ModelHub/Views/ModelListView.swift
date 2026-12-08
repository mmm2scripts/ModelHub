import SwiftUI

struct ModelListView: View {
    @EnvironmentObject var store: ModelStore

    var body: some View {
        List {
            Section {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack {
                        chip("All", selected: store.providerFilter == nil && store.capabilityFilter == nil) {
                            store.providerFilter = nil; store.capabilityFilter = nil
                        }
                        ForEach(Provider.allCases) { p in
                            chip(p.rawValue, selected: store.providerFilter == p) {
                                store.providerFilter = store.providerFilter == p ? nil : p
                            }
                        }
                        ForEach(Capability.allCases) { c in
                            chip(c.rawValue, selected: store.capabilityFilter == c) {
                                store.capabilityFilter = store.capabilityFilter == c ? nil : c
                            }
                        }
                    }
                }
                Toggle("Free only", isOn: $store.freeOnly)
            }
            .listRowBackground(Color.clear)

            Section("Free Models (\(store.filtered.count))") {
                ForEach(store.filtered) { m in
                    NavigationLink(value: m) { ModelRow(model: m) }
                }
            }
        }
        .navigationTitle("Models")
        .searchable(text: $store.search, prompt: "Search models, providers, or tasks…")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Picker("Sort", selection: $store.sort) {
                        ForEach(SortOption.allCases) { Text($0.rawValue).tag($0) }
                    }
                } label: { Label("Sort", systemImage: "arrow.up.arrow.down") }
            }
            ToolbarItem(placement: .topBarTrailing) {
                Button { Task { await store.refresh() } } label: { Label("Refresh", systemImage: "arrow.clockwise") }
            }
        }
        .overlay { if store.isLoading && store.models.isEmpty { ProgressView() } }
        .refreshable { await store.refresh() }
    }

    private func chip(_ title: String, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.subheadline.weight(.medium))
                .padding(.horizontal, 12).padding(.vertical, 6)
                .background(selected ? Theme.accent : Color.white.opacity(0.1), in: Capsule())
                .foregroundStyle(.white)
        }
        .buttonStyle(.plain)
    }
}

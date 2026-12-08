import SwiftUI
import UIKit
import UniformTypeIdentifiers

@MainActor
struct HubDashboard: View {
    @EnvironmentObject var store: ModelStore
    @State private var selectedID: String?
    let showWorkspace: Bool
    let showRankings: Bool
    let openSection: (AppSection) -> Void

    private var selected: AIModel? {
        store.filtered.first(where: { $0.id == selectedID }) ?? store.filtered.first
    }

    var body: some View {
        VStack(spacing: 9) {
            searchBar
            filters
            HStack(alignment: .top, spacing: 9) {
                VStack(spacing: 9) {
                    catalogue
                        .frame(maxHeight: .infinity)
                    if showRankings { rankings }
                }
                .frame(minWidth: 220, idealWidth: 260, maxWidth: .infinity)
                Group {
                    if let model = selected {
                        HubModelDetails(model: model).id(model.id)
                    } else {
                        VStack(spacing: 12) {
                            Image(systemName: "square.stack.3d.up").font(.largeTitle).foregroundStyle(Theme.accent)
                            Text("Model Details").font(.headline)
                            Text("Select a model to view its capabilities and API snippets.")
                                .font(.caption).foregroundStyle(.secondary).multilineTextAlignment(.center)
                        }
                        .padding(20).frame(maxWidth: .infinity, maxHeight: .infinity)
                        .hubPanel()
                    }
                }
                .frame(minWidth: 260, idealWidth: 310, maxWidth: .infinity)
                if showWorkspace {
                    UnifiedWorkspaceView(embedded: true)
                        .frame(minWidth: 252, idealWidth: 290, maxWidth: .infinity, maxHeight: .infinity)
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var searchBar: some View {
        HStack(spacing: 9) {
            HStack(spacing: 9) {
                Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
                TextField("Search models, providers, or tasks...", text: $store.search)
                    .font(.subheadline)
                    .autocorrectionDisabled()
                if !store.search.isEmpty {
                    Button { store.search = "" } label: { Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary) }
                        .buttonStyle(.plain)
                }
            }
            .padding(10).background(Theme.inset, in: RoundedRectangle(cornerRadius: 8))
            .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(Theme.line))
            Button { Task { await store.refresh() } } label: {
                if store.isLoading { ProgressView().controlSize(.small) }
                else { Image(systemName: "arrow.clockwise") }
            }
            .buttonStyle(HubSecondaryStyle())
            .disabled(store.isLoading)
            .accessibilityLabel("Refresh models")
            Menu {
                Picker("Provider", selection: $store.providerFilter) {
                    Text("All providers").tag(Provider?.none)
                    ForEach(Provider.allCases) { Text($0.rawValue).tag(Provider?.some($0)) }
                }
                Picker("Capability", selection: $store.capabilityFilter) {
                    Text("All capabilities").tag(Capability?.none)
                    ForEach(Capability.allCases) { Text($0.rawValue).tag(Capability?.some($0)) }
                }
            } label: {
                Image(systemName: "line.3.horizontal.decrease.circle")
                    .padding(9).background(Theme.inset, in: RoundedRectangle(cornerRadius: 8))
            }
            .accessibilityLabel("Filters")
        }
    }

    private var filters: some View {
        HStack(spacing: 8) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 5) {
                    chip("All", icon: nil, active: store.providerFilter == nil && store.capabilityFilter == nil) {
                        store.providerFilter = nil; store.capabilityFilter = nil
                    }
                    ForEach(Provider.allCases) { provider in
                        chip(provider.rawValue, icon: provider.systemImage, active: store.providerFilter == provider) {
                            store.providerFilter = store.providerFilter == provider ? nil : provider
                        }
                    }
                    ForEach([Capability.text, .imageGen, .code, .vision, .audio]) { cap in
                        chip(cap.rawValue, icon: cap.systemImage, active: store.capabilityFilter == cap) {
                            store.capabilityFilter = store.capabilityFilter == cap ? nil : cap
                        }
                    }
                }
            }
            Toggle("Free Only", isOn: $store.freeOnly)
                .toggleStyle(.switch).tint(Theme.accent).font(.caption2)
                .fixedSize()
            Menu {
                Picker("Sort", selection: $store.sort) {
                    ForEach(SortOption.allCases) { Text($0.rawValue).tag($0) }
                }
            } label: {
                HStack(spacing: 4) {
                    Text("Sort: \(store.sort.rawValue)").lineLimit(1)
                    Image(systemName: "chevron.down")
                }
                .font(.caption2.weight(.semibold))
                .padding(7).background(Theme.inset, in: Capsule())
            }
            .foregroundStyle(.white)
        }
    }

    private func chip(_ title: String, icon: String?, active: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 4) {
                if let icon { Image(systemName: icon) }
                Text(title)
            }
            .font(.caption2.weight(.semibold))
            .padding(.horizontal, 9).padding(.vertical, 7)
            .foregroundStyle(.white)
            .background {
                if active { Capsule().fill(Theme.redGradient) }
                else { Capsule().fill(Theme.inset).overlay(Capsule().strokeBorder(Theme.line)) }
            }
        }.buttonStyle(.plain)
    }

    private var catalogue: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("\(store.freeOnly ? "Free Models" : "Models") (\(store.filtered.count))").font(.headline)
            Text("Browse and compare models from OpenRouter, Groq and Z.ai.")
                .font(.caption2).foregroundStyle(.secondary)
            if store.isLoading && store.filtered.isEmpty {
                ProgressView("Loading live models…").frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if store.filtered.isEmpty {
                VStack(alignment: .leading, spacing: 10) {
                    Text("No matching models").font(.subheadline.bold())
                    Text("Try another filter or refresh the catalogue.").font(.caption).foregroundStyle(.secondary)
                    Button("Refresh") { Task { await store.refresh() } }.buttonStyle(HubPrimaryStyle())
                }.frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView {
                    LazyVStack(spacing: 5) {
                        ForEach(store.filtered) { model in
                            Button { selectedID = model.id } label: {
                                HubCatalogueRow(model: model, selected: selected?.id == model.id)
                            }.buttonStyle(.plain)
                        }
                    }
                }
            }
            if let message = store.errors[.openRouter] {
                Text("OpenRouter: \(message)").font(.caption2).foregroundStyle(.orange).lineLimit(2)
            }
            if let message = store.errors[.groq] {
                Button { openSection(.apiKeys) } label: {
                    Label("Groq: \(message)", systemImage: "key").font(.caption2).lineLimit(2)
                }.buttonStyle(.plain).foregroundStyle(.secondary)
            }
        }
        .padding(10).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading).hubPanel()
    }

    private var rankings: some View {
        VStack(alignment: .leading, spacing: 7) {
            HStack {
                Label("Top Rankings", systemImage: "trophy.fill").font(.subheadline.bold()).foregroundStyle(.yellow)
                Spacer(minLength: 2)
                Button("View All") { openSection(.rankings) }
                    .font(.caption2.weight(.semibold)).foregroundStyle(Theme.accent)
            }
            Text("Best free models · heuristic score").font(.caption2).foregroundStyle(.secondary)
            ForEach(Array(store.ranked().prefix(3).enumerated()), id: \.element.id) { item in
                Button {
                    store.search = ""; store.providerFilter = nil; store.capabilityFilter = nil
                    selectedID = item.element.id
                } label: {
                    HStack(spacing: 7) {
                        Text("\(item.offset + 1)").font(.caption2.bold())
                            .frame(width: 20, height: 20)
                            .background([Color.yellow, Color.gray, Color.orange][item.offset], in: Circle())
                            .foregroundStyle(.black)
                        Text(item.element.name).font(.caption).lineLimit(1)
                        Spacer(minLength: 2)
                        Label(String(format: "%.1f", item.element.score), systemImage: "star.fill")
                            .font(.caption2.bold()).foregroundStyle(.yellow)
                    }
                }.buttonStyle(.plain)
            }
        }
        .padding(10).hubPanel()
    }
}

struct HubCatalogueRow: View {
    let model: AIModel
    let selected: Bool
    var body: some View {
        HStack(alignment: .center, spacing: 8) {
            HubProviderMark(model: model)
            VStack(alignment: .leading, spacing: 4) {
                Text(model.name).font(.caption.weight(.bold)).lineLimit(2)
                Text(model.provider.rawValue).font(.caption2).foregroundStyle(.secondary)
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 3) {
                        ForEach(Capability.allCases.filter { model.capabilities.contains($0) }) { cap in
                            Label(cap.rawValue, systemImage: cap.systemImage)
                                .font(.system(size: 8, weight: .medium))
                                .padding(.horizontal, 4).padding(.vertical, 3)
                                .background(Color.white.opacity(0.07), in: Capsule())
                        }
                    }
                }
                .frame(height: 17)
            }
            Spacer(minLength: 2)
            VStack(alignment: .trailing, spacing: 6) {
                if model.isFree { FreeTag() }
                Label(String(format: "%.1f", model.score), systemImage: "star.fill")
                    .font(.caption2.bold()).foregroundStyle(.yellow)
            }
        }
        .padding(8)
        .background(selected ? Theme.accent.opacity(0.13) : Theme.inset.opacity(0.65), in: RoundedRectangle(cornerRadius: 9))
        .overlay(RoundedRectangle(cornerRadius: 9).strokeBorder(selected ? Theme.accent : Theme.line, lineWidth: 1))
    }
}

struct HubProviderMark: View {
    let model: AIModel
    var body: some View {
        Group {
            if model.provider == .groq {
                Text("G").font(.system(size: 25, weight: .heavy, design: .rounded)).foregroundStyle(Theme.accent)
            } else if model.provider == .zai {
                Text("Z").font(.system(size: 25, weight: .heavy, design: .rounded)).foregroundStyle(.cyan)
            } else {
                Image(systemName: "infinity").font(.system(size: 25, weight: .bold)).foregroundStyle(.purple)
            }
        }
        .frame(width: 36, height: 36)
        .background(Theme.inset, in: RoundedRectangle(cornerRadius: 9))
        .accessibilityLabel(model.provider.rawValue)
    }
}

@MainActor
struct HubModelDetails: View {
    @EnvironmentObject var store: ModelStore
    @EnvironmentObject var workspace: WorkspaceState
    let model: AIModel
    @State private var tab = "Overview"
    @State private var language: SnippetLanguage = .curl
    @State private var showPlayground = false
    @State private var copied = ""
    @State private var exporting = false

    private var snippet: String { SnippetBuilder.snippet(model, language: language) }

    var body: some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack {
                Text("Model Details").font(.headline)
                Spacer()
                ShareLink(item: model.modelID) { Image(systemName: "square.and.arrow.up") }.foregroundStyle(.white)
                Button { exporting = true } label: { Image(systemName: "square.and.arrow.down") }.buttonStyle(.plain)
            }
            ScrollView {
                VStack(alignment: .leading, spacing: 11) {
                    header
                    Picker("Details", selection: $tab) {
                        ForEach(["Overview", "Capabilities", "Usage", "Code"], id: \.self) { Text($0).tag($0) }
                    }.pickerStyle(.segmented)
                    tabContent
                    Button { workspace.choose(model); showPlayground = true } label: {
                        Label("Open in Workspace", systemImage: "play").frame(maxWidth: .infinity)
                    }.buttonStyle(HubPrimaryStyle()).disabled(!model.canChat || !model.isFree)
                    HStack {
                        Button { copy(model.modelID, name: "Model ID") } label: {
                            Label("Copy Model ID", systemImage: "doc.on.doc").frame(maxWidth: .infinity)
                        }.buttonStyle(HubSecondaryStyle())
                        Button { exporting = true } label: {
                            Label("Download", systemImage: "square.and.arrow.down").frame(maxWidth: .infinity)
                        }.buttonStyle(HubSecondaryStyle())
                    }
                    snippetPanel
                    if !copied.isEmpty { Text("\(copied) copied").font(.caption2).foregroundStyle(.green) }
                }
            }
        }
        .padding(10).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading).hubPanel()
        .sheet(isPresented: $showPlayground) {
            UnifiedWorkspaceView(modal: true).padding(12)
        }
        .fileExporter(isPresented: $exporting, document: HubTextFile(text: SnippetBuilder.configJSON(model)), contentType: .json, defaultFilename: "model-config") { _ in }
    }

    private var header: some View {
        HStack(alignment: .top, spacing: 9) {
            HubProviderMark(model: model)
            VStack(alignment: .leading, spacing: 6) {
                Text(model.name).font(.subheadline.bold()).fixedSize(horizontal: false, vertical: true)
                HStack(spacing: 5) {
                    Text(model.provider.rawValue).font(.caption2).foregroundStyle(.secondary)
                    if model.isFree { FreeTag() }
                }
                if let rank = store.ranked().firstIndex(where: { $0.id == model.id }) {
                    Label("#\(rank + 1) Ranked (Overall)", systemImage: "trophy.fill")
                        .font(.caption2.bold()).foregroundStyle(.yellow)
                        .padding(5).background(Theme.accent.opacity(0.15), in: Capsule())
                }
            }
        }
    }

    @ViewBuilder private var tabContent: some View {
        switch tab {
        case "Capabilities":
            VStack(alignment: .leading, spacing: 7) {
                ForEach(Capability.allCases.filter { model.capabilities.contains($0) }) { cap in
                    Label(cap.rawValue, systemImage: cap.systemImage).font(.caption)
                }
            }.frame(maxWidth: .infinity, alignment: .leading)
        case "Usage":
            Text("Choose Try This Model to use the provider's API. Add a key in Settings. Free tiers have provider-specific limits.").font(.caption).foregroundStyle(.secondary)
        case "Code":
            Text("Copy an API snippet below or download the model's JSON configuration. API keys are not included.").font(.caption).foregroundStyle(.secondary)
        default:
            Text("About").font(.subheadline.bold())
            Text(model.summary.isEmpty ? "No description provided by the API." : model.summary)
                .font(.caption).foregroundStyle(.secondary).lineLimit(7)
            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 6) {
                spec("Provider", model.provider.rawValue, model.provider.systemImage)
                spec("Cost", model.isFree ? "Free" : "Paid", "bolt")
                spec("Type", model.capabilities.contains(.text) ? "Text (LLM)" : model.capabilities.first?.rawValue ?? "Other", "text.bubble")
                spec("Score", String(format: "%.1f / 10", model.score), "star")
                spec("Context Window", model.contextLength.map(formatContext) ?? "Unknown", "square.stack")
                spec("Capabilities", Capability.allCases.filter { model.capabilities.contains($0) }.map(\.rawValue).joined(separator: " · "), "square.stack.3d.up")
            }
        }
    }

    private func spec(_ title: String, _ value: String, _ icon: String) -> some View {
        HStack(spacing: 6) {
            Image(systemName: icon).font(.caption).foregroundStyle(.secondary)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.system(size: 9)).foregroundStyle(.secondary)
                Text(value).font(.caption2.bold()).lineLimit(2)
            }
            Spacer(minLength: 0)
        }
        .padding(7).frame(maxWidth: .infinity, minHeight: 42, alignment: .leading)
        .background(Theme.inset, in: RoundedRectangle(cornerRadius: 7))
    }

    private var snippetPanel: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("API Snippet").font(.subheadline.bold())
                Spacer()
                Picker("Language", selection: $language) {
                    ForEach(SnippetLanguage.allCases) { Text($0.rawValue).tag($0) }
                }.labelsHidden().font(.caption)
            }
            ScrollView(.horizontal) {
                Text(snippet).font(.system(size: 10, design: .monospaced)).foregroundStyle(Color.green.opacity(0.85))
                    .textSelection(.enabled).padding(8)
            }
            .frame(minHeight: 70).background(Theme.canvas, in: RoundedRectangle(cornerRadius: 7))
            HStack {
                Spacer()
                Button { copy(snippet, name: "Snippet") } label: { Label("Copy", systemImage: "doc.on.doc") }
                    .buttonStyle(HubSecondaryStyle())
                ShareLink(item: snippet) { Label("Share", systemImage: "square.and.arrow.up") }.buttonStyle(HubSecondaryStyle())
            }
        }
        .padding(8).background(Theme.inset.opacity(0.7), in: RoundedRectangle(cornerRadius: 9))
    }

    private func copy(_ value: String, name: String) {
        UIPasteboard.general.string = value
        copied = name
    }
}

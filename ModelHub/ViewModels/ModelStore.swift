import Foundation
import SwiftUI

enum SortOption: String, CaseIterable, Identifiable {
    case recommended = "Recommended"
    case name = "Name"
    case context = "Context size"
    case newest = "Newest"
    var id: String { rawValue }
}

@MainActor
final class ModelStore: ObservableObject {
    @Published var models: [AIModel] = []
    @Published var isLoading = false
    @Published var errors: [Provider: String] = [:]

    @Published var search = ""
    @Published var providerFilter: Provider?
    @Published var capabilityFilter: Capability?
    @Published var freeOnly = true
    @Published var sort: SortOption = .recommended

    @Published var openRouterKey: String {
        didSet { KeychainStore.save(openRouterKey, for: Provider.openRouter.keychainKey) }
    }
    @Published var groqKey: String {
        didSet { KeychainStore.save(groqKey, for: Provider.groq.keychainKey) }
    }

    @Published var zaiKey: String {
        didSet { KeychainStore.save(zaiKey, for: Provider.zai.keychainKey) }
    }

    init() {
        openRouterKey = KeychainStore.read(Provider.openRouter.keychainKey) ?? ""
        groqKey = KeychainStore.read(Provider.groq.keychainKey) ?? ""
        zaiKey = KeychainStore.read(Provider.zai.keychainKey) ?? ""
    }

    func key(for provider: Provider) -> String {
        switch provider {
        case .openRouter: return openRouterKey
        case .groq: return groqKey
        case .zai: return zaiKey
        }
    }

    func refresh() async {
        isLoading = true
        errors = [:]
        var all: [AIModel] = ZAIService.catalogue()

        do { all += try await OpenRouterService.fetchModels() }
        catch { errors[.openRouter] = error.localizedDescription }

        do { all += try await GroqService.fetchModels(apiKey: groqKey) }
        catch { errors[.groq] = error.localizedDescription }

        models = all
        isLoading = false
    }

    var filtered: [AIModel] {
        var r = models
        if freeOnly { r = r.filter { $0.isFree } }
        if let p = providerFilter { r = r.filter { $0.provider == p } }
        if let c = capabilityFilter { r = r.filter { $0.capabilities.contains(c) } }
        let q = search.trimmingCharacters(in: .whitespaces)
        if !q.isEmpty {
            r = r.filter {
                $0.name.localizedCaseInsensitiveContains(q)
                || $0.modelID.localizedCaseInsensitiveContains(q)
                || $0.summary.localizedCaseInsensitiveContains(q)
                || $0.provider.rawValue.localizedCaseInsensitiveContains(q)
            }
        }
        switch sort {
        case .recommended: r.sort { $0.score > $1.score }
        case .name: r.sort { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
        case .context: r.sort { ($0.contextLength ?? 0) > ($1.contextLength ?? 0) }
        case .newest: r.sort { ($0.created ?? .distantPast) > ($1.created ?? .distantPast) }
        }
        return r
    }

    func ranked(_ capability: Capability? = nil) -> [AIModel] {
        models
            .filter { m in
                guard m.isFree else { return false }
                guard let c = capability else { return true }
                return m.capabilities.contains(c)
            }
            .sorted { $0.score > $1.score }
    }
}

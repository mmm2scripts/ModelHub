import Foundation

/// A conservative, curated list of GLM models with free input and output
/// according to https://docs.z.ai/guides/overview/pricing (2026-12-08).
/// Not a live availability or quota check. Never fall back to paid models.
enum ZAIService {
    static let freeIDs: Set<String> = ["glm-4.7-flash", "glm-4.5-flash", "glm-4.6v-flash"]

    static func catalogue() -> [AIModel] {
        let entries: [(String, String, String, Set<Capability>)] = [
            ("glm-4.7-flash", "GLM-4.7-Flash", "Free GLM text and coding model from Z.ai.", [.text, .code]),
            ("glm-4.5-flash", "GLM-4.5-Flash", "Free GLM model for chat, reasoning and coding.", [.text, .code]),
            ("glm-4.6v-flash", "GLM-4.6V-Flash", "Free GLM vision-capable model. ModelHub currently supports text prompts only.", [.text, .vision])
        ]
        return entries.map { id, name, summary, caps in
            AIModel(id: "zai/" + id, modelID: id, name: name, provider: .zai,
                    summary: summary + " API key required; provider limits apply.",
                    contextLength: nil, capabilities: caps, isFree: true, created: nil,
                    score: Ranker.score(modelID: id, name: name, contextLength: nil,
                                        capabilities: caps, created: nil))
        }
    }
}

import Foundation

enum Provider: String, CaseIterable, Identifiable, Hashable {
    case openRouter = "OpenRouter"
    case groq = "Groq"
    case zai = "Z.ai"

    var id: String { rawValue }

    var baseURL: URL {
        switch self {
        case .openRouter: return URL(string: "https://openrouter.ai/api/v1")!
        case .groq: return URL(string: "https://api.groq.com/openai/v1")!
        case .zai: return URL(string: "https://api.z.ai/api/paas/v4")!
        }
    }

    var envName: String {
        switch self {
        case .openRouter: return "OPENROUTER_API_KEY"
        case .groq: return "GROQ_API_KEY"
        case .zai: return "ZAI_API_KEY"
        }
    }

    var keychainKey: String { "apikey.\(rawValue.lowercased())" }

    var systemImage: String {
        switch self {
        case .openRouter: return "arrow.triangle.branch"
        case .groq: return "bolt.fill"
        case .zai: return "sparkle"
        }
    }

    var keysURL: URL {
        switch self {
        case .openRouter: return URL(string: "https://openrouter.ai/keys")!
        case .groq: return URL(string: "https://console.groq.com/keys")!
        case .zai: return URL(string: "https://z.ai/manage-apikey/apikey-list")!
        }
    }
}

enum Capability: String, CaseIterable, Identifiable, Hashable {
    case text = "Text"
    case imageGen = "Image Gen"
    case vision = "Vision"
    case audio = "Audio"
    case code = "Code"

    var id: String { rawValue }

    var systemImage: String {
        switch self {
        case .text: return "text.alignleft"
        case .imageGen: return "photo.artframe"
        case .vision: return "eye"
        case .audio: return "waveform"
        case .code: return "chevron.left.forwardslash.chevron.right"
        }
    }
}

struct AIModel: Identifiable, Hashable {
    let id: String            // "provider/modelID"
    let modelID: String       // ID to send to the API
    let name: String
    let provider: Provider
    let summary: String
    let contextLength: Int?
    let capabilities: Set<Capability>
    let isFree: Bool
    let created: Date?
    var score: Double

    static func == (l: AIModel, r: AIModel) -> Bool { l.id == r.id }
    func hash(into h: inout Hasher) { h.combine(id) }

    var canChat: Bool { capabilities.contains(.text) || capabilities.contains(.imageGen) }
}

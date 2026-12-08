import Foundation

enum GroqService {
    private struct Item: Decodable {
        let id: String
        let ownedBy: String?
        let created: Double?
        let active: Bool?
        let contextWindow: Int?
    }
    private struct Response: Decodable { let data: [Lossy<Item>] }

    /// Groq's model list requires an API key. Models are available on Groq's free tier (rate limited).
    static func fetchModels(apiKey: String) async throws -> [AIModel] {
        guard !apiKey.isEmpty else { throw APIError.missingKey("Groq") }
        var req = URLRequest(url: Provider.groq.baseURL.appendingPathComponent("models"))
        req.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
        let (data, resp) = try await URLSession.shared.data(for: req)
        guard let http = resp as? HTTPURLResponse else { throw APIError.badResponse }
        guard (200..<300).contains(http.statusCode) else {
            throw APIError.http(http.statusCode, APIError.message(from: data))
        }
        let dec = JSONDecoder()
        dec.keyDecodingStrategy = .convertFromSnakeCase
        let decoded = try dec.decode(Response.self, from: data)

        return decoded.data.compactMap { $0.value }.filter { $0.active != false }.map { item in
            let id = item.id.lowercased()
            var caps: Set<Capability> = []
            if id.contains("whisper") || id.contains("tts") || id.contains("orpheus") { caps.insert(.audio) }
            else { caps.insert(.text) }
            if id.contains("llama-4") || id.contains("vision") { caps.insert(.vision) }
            if id.contains("code") { caps.insert(.code) }
            let created = item.created.map { Date(timeIntervalSince1970: $0) }
            let owner = item.ownedBy.map { " · by \($0)" } ?? ""
            return AIModel(
                id: "groq/\(item.id)", modelID: item.id, name: item.id, provider: .groq,
                summary: "Served on Groq\(owner). Free tier is rate limited.",
                contextLength: item.contextWindow, capabilities: caps, isFree: true, created: created,
                score: Ranker.score(modelID: item.id, name: item.id, contextLength: item.contextWindow,
                                    capabilities: caps, created: created))
        }
    }
}

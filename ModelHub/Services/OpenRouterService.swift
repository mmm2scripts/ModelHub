import Foundation

enum OpenRouterService {
    private struct Price: Decodable {
        let value: Double
        init(from decoder: Decoder) throws {
            let c = try decoder.singleValueContainer()
            if let s = try? c.decode(String.self) { value = Double(s) ?? 0 }
            else if let n = try? c.decode(Double.self) { value = n }
            else { value = 0 }
        }
    }
    private struct Pricing: Decodable { let prompt: Price?; let completion: Price? }
    private struct Arch: Decodable {
        let inputModalities: [String]?
        let outputModalities: [String]?
    }
    private struct Item: Decodable {
        let id: String
        let name: String?
        let description: String?
        let contextLength: Int?
        let created: Double?
        let pricing: Pricing?
        let architecture: Arch?
    }
    private struct Response: Decodable { let data: [Lossy<Item>] }

    /// The OpenRouter model list is public; a key is not required.
    static func fetchModels() async throws -> [AIModel] {
        let url = Provider.openRouter.baseURL.appendingPathComponent("models")
        let (data, resp) = try await URLSession.shared.data(from: url)
        guard let http = resp as? HTTPURLResponse else { throw APIError.badResponse }
        guard (200..<300).contains(http.statusCode) else {
            throw APIError.http(http.statusCode, APIError.message(from: data))
        }
        let dec = JSONDecoder()
        dec.keyDecodingStrategy = .convertFromSnakeCase
        let decoded = try dec.decode(Response.self, from: data)

        return decoded.data.compactMap { $0.value }.map { item in
            let free = item.id.hasSuffix(":free")
                || ((item.pricing?.prompt?.value ?? -1) == 0 && (item.pricing?.completion?.value ?? -1) == 0)

            let ins = Set((item.architecture?.inputModalities ?? []).map { $0.lowercased() })
            let outs = Set((item.architecture?.outputModalities ?? []).map { $0.lowercased() })
            var caps: Set<Capability> = []
            if outs.contains("text") || outs.isEmpty { caps.insert(.text) }
            if outs.contains("image") { caps.insert(.imageGen) }
            if ins.contains("image") { caps.insert(.vision) }
            if ins.contains("audio") || outs.contains("audio") { caps.insert(.audio) }
            let lower = item.id.lowercased()
            if ["code", "coder", "codestral", "devstral"].contains(where: { lower.contains($0) }) { caps.insert(.code) }

            let created = item.created.map { Date(timeIntervalSince1970: $0) }
            let name = item.name ?? item.id
            return AIModel(
                id: "openrouter/\(item.id)", modelID: item.id, name: name, provider: .openRouter,
                summary: item.description ?? "", contextLength: item.contextLength,
                capabilities: caps, isFree: free, created: created,
                score: Ranker.score(modelID: item.id, name: name, contextLength: item.contextLength,
                                    capabilities: caps, created: created))
        }
    }
}

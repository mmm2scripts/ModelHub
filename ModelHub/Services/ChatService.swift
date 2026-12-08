import Foundation

/// OpenRouter, Groq and Z.ai expose OpenAI-compatible /chat/completions.
enum ChatService {
    struct Reply { let text: String; let images: [String] }

    static func send(model: AIModel, history: [(role: String, content: String)], apiKey: String) async throws -> Reply {
        guard !apiKey.isEmpty else { throw APIError.missingKey(model.provider.rawValue) }
        var req = URLRequest(url: model.provider.baseURL.appendingPathComponent("chat/completions"))
        req.httpMethod = "POST"
        req.timeoutInterval = 120
        req.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        if model.provider == .openRouter { req.setValue("ModelHub iOS", forHTTPHeaderField: "X-Title") }

        var body: [String: Any] = [
            "model": model.modelID,
            "messages": history.map { ["role": $0.role, "content": $0.content] }
        ]
        if model.provider == .zai {
            // This app only sends requests to the documented free GLM allowlist.
            guard ZAIService.freeIDs.contains(model.modelID) else {
                throw APIError.http(400, "This GLM model is not in the free catalogue.")
            }
            body["stream"] = false
        }
        if model.capabilities.contains(.imageGen) {
            body["modalities"] = model.capabilities.contains(.text) ? ["image", "text"] : ["image"]
        }
        req.httpBody = try JSONSerialization.data(withJSONObject: body)

        let (data, resp) = try await URLSession.shared.data(for: req)
        guard let http = resp as? HTTPURLResponse else { throw APIError.badResponse }
        guard (200..<300).contains(http.statusCode) else {
            throw APIError.http(http.statusCode, APIError.message(from: data))
        }
        guard let obj = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              let choice = (obj["choices"] as? [[String: Any]])?.first,
              let message = choice["message"] as? [String: Any] else { throw APIError.badResponse }

        let text = (message["content"] as? String) ?? ""
        var images: [String] = []
        if let imgs = message["images"] as? [[String: Any]] {
            for i in imgs {
                if let u = (i["image_url"] as? [String: Any])?["url"] as? String { images.append(u) }
            }
        }
        return Reply(text: text, images: images)
    }
}

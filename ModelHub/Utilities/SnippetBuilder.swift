import Foundation

enum SnippetLanguage: String, CaseIterable, Identifiable {
    case curl = "cURL", python = "Python", swift = "Swift"
    var id: String { rawValue }
}

enum SnippetBuilder {
    static func snippet(_ m: AIModel, language: SnippetLanguage) -> String {
        let base = m.provider.baseURL.absoluteString
        let env = m.provider.envName
        switch language {
        case .curl:
            return """
            curl \(base)/chat/completions \\
              -H "Authorization: Bearer $\(env)" \\
              -H "Content-Type: application/json" \\
              -d '{"model": "\(m.modelID)", "messages": [{"role": "user", "content": "Hello!"}]}'
            """
        case .python:
            return """
            from openai import OpenAI
            import os

            client = OpenAI(base_url="\(base)", api_key=os.environ["\(env)"])
            resp = client.chat.completions.create(
                model="\(m.modelID)",
                messages=[{"role": "user", "content": "Hello!"}],
            )
            print(resp.choices[0].message.content)
            """
        case .swift:
            return """
            var req = URLRequest(url: URL(string: "\(base)/chat/completions")!)
            req.httpMethod = "POST"
            req.setValue("Bearer \\(apiKey)", forHTTPHeaderField: "Authorization")
            req.setValue("application/json", forHTTPHeaderField: "Content-Type")
            req.httpBody = try JSONSerialization.data(withJSONObject: [
                "model": "\(m.modelID)",
                "messages": [["role": "user", "content": "Hello!"]]
            ])
            let (data, _) = try await URLSession.shared.data(for: req)
            """
        }
    }

    static func configJSON(_ m: AIModel) -> String {
        let dict: [String: Any] = [
            "provider": m.provider.rawValue,
            "model": m.modelID,
            "name": m.name,
            "base_url": m.provider.baseURL.absoluteString,
            "capabilities": Capability.allCases.filter { m.capabilities.contains($0) }.map { $0.rawValue },
            "context_length": m.contextLength ?? 0,
            "free": m.isFree,
            "score": m.score
        ]
        guard let data = try? JSONSerialization.data(withJSONObject: dict,
                options: [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]) else { return "{}" }
        return String(data: data, encoding: .utf8) ?? "{}"
    }
}

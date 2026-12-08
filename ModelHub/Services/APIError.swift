import Foundation

enum APIError: LocalizedError {
    case missingKey(String)
    case badResponse
    case http(Int, String)

    var errorDescription: String? {
        switch self {
        case .missingKey(let p): return "Add your \(p) API key in Settings."
        case .badResponse: return "Unexpected response from the server."
        case .http(let code, let msg): return "HTTP \(code): \(msg)"
        }
    }

    static func message(from data: Data) -> String {
        if let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
           let err = obj["error"] as? [String: Any], let m = err["message"] as? String { return m }
        return String(String(data: data, encoding: .utf8)?.prefix(200) ?? "Unknown error")
    }
}

struct Lossy<T: Decodable>: Decodable {
    let value: T?
    init(from decoder: Decoder) throws { value = try? T(from: decoder) }
}

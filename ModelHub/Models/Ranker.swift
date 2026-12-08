import Foundation

/// Heuristic ranking (0–10). There is no official "best model" API, so this
/// combines size, context window, recency and capability breadth. Tweak freely.
enum Ranker {
    static func parameterCountB(in text: String) -> Double? {
        let lower = text.lowercased()
        guard let re = try? NSRegularExpression(pattern: #"(\d+(?:\.\d+)?)b(?![a-z])"#) else { return nil }
        var best: Double?
        re.enumerateMatches(in: lower, range: NSRange(lower.startIndex..., in: lower)) { match, _, _ in
            guard let match, let r = Range(match.range(at: 1), in: lower), let v = Double(lower[r]) else { return }
            best = max(best ?? 0, v)
        }
        return best
    }

    static func score(modelID: String, name: String, contextLength: Int?,
                      capabilities: Set<Capability>, created: Date?) -> Double {
        var s = 1.0

        // Size (up to 4)
        if let b = parameterCountB(in: modelID) ?? parameterCountB(in: name) {
            s += min(4.0, max(0, log10(b) / log10(400.0) * 4.0))
        } else {
            s += 2.4 // unknown size (e.g. closed models): assume mid-high
        }

        // Context window (up to 2): 4K -> 0, 1M -> 2
        if let c = contextLength, c > 0 {
            s += min(2.0, max(0, log2(Double(c) / 4096.0) / 8.0 * 2.0))
        }

        // Recency (up to 2)
        if let d = created {
            let years = Date().timeIntervalSince(d) / 31_536_000
            s += max(0, 2.0 - years * 0.8)
        } else {
            s += 0.8
        }

        // Capability breadth (up to 1.2)
        s += min(1.2, Double(capabilities.subtracting([.text]).count) * 0.4)

        return (min(10, s) * 10).rounded() / 10
    }
}

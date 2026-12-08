import SwiftUI

enum Theme {
    static let accent = Color(red: 0.93, green: 0.13, blue: 0.18)
    static let card = Color(white: 0.12)
}

func formatContext(_ n: Int) -> String {
    if n >= 1_000_000 { return String(format: "%.1fM", Double(n) / 1_000_000) }
    if n >= 1000 { return "\(n / 1000)K" }
    return "\(n)"
}

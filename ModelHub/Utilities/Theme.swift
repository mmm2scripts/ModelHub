import SwiftUI

enum Theme {
    static let accent = Color(red: 1.0, green: 0.13, blue: 0.19)
    static let canvas = Color(white: 0.035)
    static let card = Color(white: 0.075)
    static let inset = Color(white: 0.105)
    static let line = Color.white.opacity(0.11)
    static let redGradient = LinearGradient(colors: [Color(red: 1, green: 0.22, blue: 0.25), Color(red: 0.62, green: 0.025, blue: 0.06)], startPoint: .topLeading, endPoint: .bottomTrailing)
}

struct HubPanel: ViewModifier {
    func body(content: Content) -> some View {
        content
            .background(Theme.card, in: RoundedRectangle(cornerRadius: 13))
            .overlay(RoundedRectangle(cornerRadius: 13).strokeBorder(Theme.line, lineWidth: 1))
    }
}

extension View {
    func hubPanel() -> some View { modifier(HubPanel()) }
}

struct HubPrimaryStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.subheadline.weight(.semibold))
            .padding(.horizontal, 12)
            .padding(.vertical, 9)
            .foregroundStyle(.white)
            .background(Theme.redGradient, in: RoundedRectangle(cornerRadius: 9))
            .overlay(RoundedRectangle(cornerRadius: 9).strokeBorder(Color.red.opacity(0.8), lineWidth: 1))
            .opacity(configuration.isPressed ? 0.75 : 1)
    }
}

struct HubSecondaryStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.caption.weight(.semibold))
            .padding(.horizontal, 9)
            .padding(.vertical, 8)
            .foregroundStyle(.white)
            .background(Theme.inset, in: RoundedRectangle(cornerRadius: 8))
            .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(Theme.line, lineWidth: 1))
            .opacity(configuration.isPressed ? 0.65 : 1)
    }
}

struct HubLogo: View {
    var size: CGFloat = 34
    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: size * 0.24)
                .fill(LinearGradient(colors: [Color.red.opacity(0.35), .black], startPoint: .topLeading, endPoint: .bottomTrailing))
            RoundedRectangle(cornerRadius: size * 0.24)
                .strokeBorder(Theme.accent, lineWidth: 1)
            Image(systemName: "square.stack.3d.up.fill")
                .font(.system(size: size * 0.52, weight: .bold))
                .foregroundStyle(.white, Theme.accent)
        }
        .frame(width: size, height: size)
        .shadow(color: Theme.accent.opacity(0.3), radius: 8)
        .accessibilityHidden(true)
    }
}

func formatContext(_ n: Int) -> String {
    if n >= 1_000_000 { return String(format: "%.1fM", Double(n) / 1_000_000) }
    if n >= 1000 { return "\(n / 1000)K" }
    return "\(n)"
}

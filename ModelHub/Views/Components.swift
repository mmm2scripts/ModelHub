import SwiftUI
import UIKit

struct FreeTag: View {
    var body: some View {
        Text("Free")
            .font(.caption2.bold())
            .padding(.horizontal, 7).padding(.vertical, 3)
            .background(Color.green.opacity(0.85), in: Capsule())
            .foregroundStyle(.white)
    }
}

struct CapabilityChips: View {
    let capabilities: Set<Capability>
    var body: some View {
        HStack(spacing: 5) {
            ForEach(Capability.allCases.filter { capabilities.contains($0) }) { c in
                Label(c.rawValue, systemImage: c.systemImage)
                    .font(.caption2)
                    .padding(.horizontal, 6).padding(.vertical, 3)
                    .background(Color.white.opacity(0.1), in: Capsule())
            }
        }
    }
}

struct ProviderIcon: View {
    let provider: Provider
    var body: some View {
        Image(systemName: provider.systemImage)
            .font(.title3)
            .frame(width: 40, height: 40)
            .background(Theme.accent.opacity(0.18), in: RoundedRectangle(cornerRadius: 10))
            .foregroundStyle(Theme.accent)
    }
}

struct RankBadge: View {
    let rank: Int
    var body: some View {
        Text("\(rank)")
            .font(.subheadline.bold())
            .frame(width: 28, height: 28)
            .background(color, in: Circle())
            .foregroundStyle(.black)
    }
    private var color: Color {
        switch rank {
        case 1: return .yellow
        case 2: return Color(white: 0.8)
        case 3: return .orange
        default: return Color(white: 0.5)
        }
    }
}

struct ModelRow: View {
    let model: AIModel
    var rank: Int? = nil
    var body: some View {
        HStack(spacing: 12) {
            if let rank { RankBadge(rank: rank) }
            ProviderIcon(provider: model.provider)
            VStack(alignment: .leading, spacing: 4) {
                Text(model.name).font(.headline).lineLimit(1)
                Text(subtitle).font(.caption).foregroundStyle(.secondary)
                CapabilityChips(capabilities: model.capabilities)
            }
            Spacer(minLength: 4)
            VStack(alignment: .trailing, spacing: 6) {
                if model.isFree { FreeTag() }
                Label(String(format: "%.1f", model.score), systemImage: "star.fill")
                    .font(.caption.bold())
                    .foregroundStyle(.yellow)
            }
        }
        .padding(.vertical, 4)
    }
    private var subtitle: String {
        var s = model.provider.rawValue
        if let c = model.contextLength { s += " · \(formatContext(c)) context" }
        return s
    }
}

struct StatCard: View {
    let title: String
    let value: String
    let icon: String
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Image(systemName: icon).foregroundStyle(Theme.accent)
            Text(value).font(.title2.bold())
            Text(title).font(.caption).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .background(Theme.card, in: RoundedRectangle(cornerRadius: 14))
    }
}

struct ErrorBanner: View {
    let provider: Provider
    let message: String
    var body: some View {
        Label("\(provider.rawValue): \(message)", systemImage: "exclamationmark.triangle.fill")
            .font(.footnote)
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.orange.opacity(0.18), in: RoundedRectangle(cornerRadius: 12))
    }
}

struct GeneratedImage: View {
    let source: String
    var body: some View {
        if source.hasPrefix("data:"),
           let comma = source.firstIndex(of: ","),
           let data = Data(base64Encoded: String(source[source.index(after: comma)...])),
           let ui = UIImage(data: data) {
            Image(uiImage: ui).resizable().scaledToFit()
                .clipShape(RoundedRectangle(cornerRadius: 12))
        } else if let url = URL(string: source) {
            AsyncImage(url: url) { $0.resizable().scaledToFit() } placeholder: { ProgressView() }
                .clipShape(RoundedRectangle(cornerRadius: 12))
        }
    }
}

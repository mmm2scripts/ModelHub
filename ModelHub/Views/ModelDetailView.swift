import SwiftUI
import UIKit

struct ModelDetailView: View {
    @EnvironmentObject var workspace: WorkspaceState
    let model: AIModel
    @State private var language: SnippetLanguage = .curl
    @State private var showPlayground = false
    @State private var copied: String?

    private let cols = [GridItem(.flexible()), GridItem(.flexible())]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                HStack(spacing: 12) {
                    ProviderIcon(provider: model.provider)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(model.name).font(.title3.bold())
                        HStack {
                            Text(model.provider.rawValue).font(.caption).foregroundStyle(.secondary)
                            if model.isFree { FreeTag() }
                            Label(String(format: "%.1f / 10", model.score), systemImage: "star.fill")
                                .font(.caption.bold()).foregroundStyle(.yellow)
                        }
                    }
                }
                CapabilityChips(capabilities: model.capabilities)

                if !model.summary.isEmpty {
                    Text("About").font(.headline)
                    Text(model.summary).font(.subheadline).foregroundStyle(.secondary)
                }

                LazyVGrid(columns: cols, spacing: 10) {
                    spec("Provider", model.provider.rawValue, model.provider.systemImage)
                    spec("Cost", model.isFree ? "Free" : "Paid", "dollarsign.circle")
                    spec("Context", model.contextLength.map(formatContext) ?? "—", "text.line.first.and.arrowtriangle.forward")
                    spec("Model ID", model.modelID, "number")
                }

                Button { workspace.choose(model); showPlayground = true } label: {
                    Label("Open in Workspace", systemImage: "play.fill").frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
                .disabled(!model.canChat || !model.isFree)

                HStack {
                    Button { copy(model.modelID, label: "Model ID") } label: {
                        Label("Copy Model ID", systemImage: "doc.on.doc").frame(maxWidth: .infinity)
                    }
                    ShareLink(item: SnippetBuilder.configJSON(model)) {
                        Label("Download Config", systemImage: "square.and.arrow.down").frame(maxWidth: .infinity)
                    }
                }
                .buttonStyle(.bordered)

                Text("API Snippet").font(.headline)
                Picker("Language", selection: $language) {
                    ForEach(SnippetLanguage.allCases) { Text($0.rawValue).tag($0) }
                }
                .pickerStyle(.segmented)

                let code = SnippetBuilder.snippet(model, language: language)
                ScrollView(.horizontal) {
                    Text(code)
                        .font(.system(.footnote, design: .monospaced))
                        .textSelection(.enabled)
                        .padding(12)
                }
                .background(Color.black.opacity(0.4), in: RoundedRectangle(cornerRadius: 12))

                HStack {
                    Button { copy(code, label: "Snippet") } label: { Label("Copy", systemImage: "doc.on.doc") }
                    ShareLink(item: code) { Label("Share", systemImage: "square.and.arrow.up") }
                    if let copied { Text("\(copied) copied").font(.caption).foregroundStyle(.green) }
                }
                .buttonStyle(.bordered)
            }
            .padding()
        }
        .navigationTitle("Model Details")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $showPlayground) {
            UnifiedWorkspaceView(modal: true).padding(12)
        }
    }

    private func spec(_ title: String, _ value: String, _ icon: String) -> some View {
        HStack(spacing: 10) {
            Image(systemName: icon).foregroundStyle(Theme.accent)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.caption2).foregroundStyle(.secondary)
                Text(value).font(.footnote.weight(.semibold)).lineLimit(2)
            }
            Spacer(minLength: 0)
        }
        .padding(12)
        .background(Theme.card, in: RoundedRectangle(cornerRadius: 12))
    }

    private func copy(_ text: String, label: String) {
        UIPasteboard.general.string = text
        copied = label
        Task {
            try? await Task.sleep(nanoseconds: 1_500_000_000)
            copied = nil
        }
    }
}

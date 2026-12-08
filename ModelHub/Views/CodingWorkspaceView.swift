import SwiftUI
import UIKit
import UniformTypeIdentifiers

struct HubTextFile: FileDocument {
    static var readableContentTypes: [UTType] { [.plainText, .json, .sourceCode] }
    var text: String
    init(text: String) { self.text = text }
    init(configuration: ReadConfiguration) throws {
        guard let data = configuration.file.regularFileContents,
              let decoded = String(data: data, encoding: .utf8) else {
            throw CocoaError(.fileReadCorruptFile)
        }
        text = decoded
    }
    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: Data(text.utf8))
    }
}

@MainActor
struct CodingWorkspaceView: View {
    @EnvironmentObject var store: ModelStore
    @State private var selectedID: String?
    @State private var mode = "Code"
    @State private var language = "Python"
    @State private var code = """
    # Fibonacci with memoization
    from functools import lru_cache

    @lru_cache(maxsize=None)
    def fib(n):
        if n < 2:
            return n
        return fib(n - 1) + fib(n - 2)

    print([fib(i) for i in range(10)])
    """
    @State private var prompt = ""
    @State private var result = ""
    @State private var busy = false
    @State private var failed = false
    @State private var exporting = false
    @State private var copied = false

    private var candidates: [AIModel] {
        let text = store.ranked().filter { $0.capabilities.contains(.text) && !$0.capabilities.contains(.imageGen) }
        return text.filter { $0.capabilities.contains(.code) } + text.filter { !$0.capabilities.contains(.code) }
    }
    private var selected: AIModel? {
        candidates.first(where: { $0.id == selectedID }) ?? candidates.first
    }
    private var fileName: String {
        switch language {
        case "Python": return "main.py"
        case "Swift": return "main.swift"
        case "JavaScript": return "main.js"
        default: return "main.txt"
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                Image(systemName: "chevron.left.forwardslash.chevron.right").foregroundStyle(Theme.accent)
                Text("Coding Workspace").font(.headline).lineLimit(1)
                Spacer(minLength: 2)
            }
            Text("Generate, edit and review code with free AI models.")
                .font(.caption2).foregroundStyle(.secondary)
            modelPicker
            Picker("Workspace mode", selection: $mode) {
                ForEach(["Chat", "Code", "Generate File"], id: \.self) { Text($0).tag($0) }
            }.pickerStyle(.segmented)
            ScrollView {
                VStack(alignment: .leading, spacing: 9) {
                    if mode == "Chat" || mode == "Generate File" {
                        Text(mode == "Chat" ? "Ask a coding question" : "Describe the file to generate")
                            .font(.caption.bold())
                        TextField("Enter a prompt...", text: $prompt, axis: .vertical)
                            .lineLimit(3...7).padding(8)
                            .background(Theme.inset, in: RoundedRectangle(cornerRadius: 8))
                    }
                    if mode != "Chat" { editor }
                    actions
                    resultPanel
                }
            }
        }
        .padding(10)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .hubPanel()
        .fileExporter(isPresented: $exporting, document: HubTextFile(text: code), contentType: .plainText, defaultFilename: fileName) { _ in }
    }

    private var modelPicker: some View {
        Menu {
            ForEach(candidates) { model in
                Button {
                    selectedID = model.id
                } label: {
                    if selected?.id == model.id { Label(model.name, systemImage: "checkmark") }
                    else { Text(model.name) }
                }
            }
        } label: {
            HStack(spacing: 6) {
                Image(systemName: selected?.provider.systemImage ?? "cpu").foregroundStyle(.purple)
                Text(selected?.name ?? "Choose a model").lineLimit(1)
                Spacer(minLength: 2)
                if selected?.isFree == true { FreeTag() }
                Image(systemName: "chevron.down").font(.caption2)
            }
            .font(.caption.weight(.semibold))
            .padding(8).background(Theme.inset, in: RoundedRectangle(cornerRadius: 8))
        }
        .foregroundStyle(.white)
    }

    private var editor: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Picker("Language", selection: $language) {
                    ForEach(["Python", "Swift", "JavaScript", "Text"], id: \.self) { Text($0).tag($0) }
                }.labelsHidden().font(.caption)
                Spacer(minLength: 0)
                Button { copyCode() } label: { Image(systemName: "doc.on.doc") }.buttonStyle(.plain)
                Button { exporting = true } label: { Image(systemName: "square.and.arrow.down") }.buttonStyle(.plain)
            }
            HStack(alignment: .top, spacing: 5) {
                VStack(alignment: .trailing, spacing: 0) {
                    ForEach(1...max(1, min(200, code.components(separatedBy: "\n").count)), id: \.self) { line in
                        Text("\(line)")
                            .font(.system(size: 10, design: .monospaced))
                            .foregroundStyle(.secondary)
                            .frame(height: 15)
                    }
                }
                .padding(.top, 8)
                TextEditor(text: $code)
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundStyle(Color(red: 0.5, green: 0.87, blue: 0.72))
                    .autocorrectionDisabled()
                    .textInputAutocapitalization(.never)
                    .scrollContentBackground(.hidden)
                    .frame(height: 240)
            }
            .frame(height: 240, alignment: .top)
            .clipped()
            .padding(5).background(Theme.canvas, in: RoundedRectangle(cornerRadius: 8))
        }
        .padding(7).background(Theme.inset, in: RoundedRectangle(cornerRadius: 9))
    }

    private var actions: some View {
        HStack(spacing: 5) {
            Button { Task { await submit() } } label: {
                HStack(spacing: 4) {
                    if busy { ProgressView().controlSize(.small) }
                    else { Image(systemName: "sparkles") }
                    Text(mode == "Code" ? "Review" : mode == "Chat" ? "Ask" : "Generate")
                }.frame(maxWidth: .infinity)
            }.buttonStyle(HubPrimaryStyle())
                .disabled(busy || selected == nil || (mode == "Code" ? code.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty : prompt.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty))
            Button { copyCode() } label: { Image(systemName: "doc.on.doc") }.buttonStyle(HubSecondaryStyle())
            Button { exporting = true } label: { Image(systemName: "square.and.arrow.down") }.buttonStyle(HubSecondaryStyle())
        }
    }

    private var resultPanel: some View {
        VStack(alignment: .leading, spacing: 7) {
            HStack {
                Text("Result").font(.subheadline.bold())
                Spacer()
                if busy { Text("Working…").font(.caption2).foregroundStyle(.secondary) }
                else if failed { Label("Error", systemImage: "exclamationmark.circle").font(.caption2).foregroundStyle(.orange) }
                else if !result.isEmpty { Label("AI response", systemImage: "checkmark.circle.fill").font(.caption2).foregroundStyle(.green) }
            }
            Text(result.isEmpty ? "AI-generated feedback appears here. Code is not executed on-device." : result)
                .font(.system(size: 11, design: .monospaced))
                .foregroundStyle(failed ? Color.orange : result.isEmpty ? Color.secondary : Color.green.opacity(0.9))
                .textSelection(.enabled)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(9).background(Theme.canvas, in: RoundedRectangle(cornerRadius: 7))
            if copied { Text("Code copied").font(.caption2).foregroundStyle(.green) }
        }
        .padding(8).background(Theme.inset, in: RoundedRectangle(cornerRadius: 9))
    }

    private func copyCode() {
        UIPasteboard.general.string = code
        copied = true
    }

    private func submit() async {
        guard let model = selected, !busy else { return }
        let key = store.key(for: model.provider)
        guard !key.isEmpty else {
            failed = true
            result = APIError.missingKey(model.provider.rawValue).localizedDescription
            return
        }
        let requestedMode = mode
        let request: String
        switch requestedMode {
        case "Code":
            request = "Review this \(language) code for correctness and suggest improvements. Do not claim to have executed it.\n\n\(code)"
        case "Generate File":
            request = "Generate a \(language) source file for this request. Return only source code, without markdown fences.\n\n\(prompt)"
        default:
            request = prompt
        }
        busy = true; failed = false; result = ""
        defer { busy = false }
        do {
            let reply = try await ChatService.send(model: model, history: [(role: "user", content: request)], apiKey: key)
            result = reply.text.isEmpty ? "The model returned no text." : reply.text
            if requestedMode == "Generate File", !reply.text.isEmpty { code = stripFence(reply.text) }
        } catch {
            failed = true
            result = error.localizedDescription
        }
    }

    private func stripFence(_ value: String) -> String {
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        let lines = trimmed.components(separatedBy: "\n")
        let fence = String(repeating: "\u{60}", count: 3)
        if lines.count >= 2, lines.first?.hasPrefix(fence) == true, lines.last == fence {
            return lines.dropFirst().dropLast().joined(separator: "\n")
        }
        return trimmed
    }
}

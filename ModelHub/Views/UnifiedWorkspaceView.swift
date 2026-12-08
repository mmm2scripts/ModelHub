import SwiftUI
import UIKit
import UniformTypeIdentifiers

enum WorkspaceMode: String, CaseIterable, Identifiable, Hashable {
    case chat = "Chat", code = "Code", image = "Image", file = "Files"
    var id: String { rawValue }
    var icon: String {
        switch self {
        case .chat: return "bubble.left.and.bubble.right"
        case .code: return "chevron.left.forwardslash.chevron.right"
        case .image: return "photo"
        case .file: return "doc.text"
        }
    }
    var subtitle: String {
        switch self {
        case .chat: return "Ask anything and continue the conversation."
        case .code: return "Write, explain, debug and improve source code."
        case .image: return "Generate images with supported free models."
        case .file: return "Create or edit a text or source file."
        }
    }
    func supports(_ model: AIModel) -> Bool {
        switch self {
        case .image: return model.provider == .openRouter && model.capabilities.contains(.imageGen)
        default: return model.capabilities.contains(.text) && !model.capabilities.contains(.imageGen)
        }
    }
}

struct WorkspaceMessage: Identifiable {
    let id = UUID()
    let role: String
    let text: String
    var modelName = ""
    var images: [String] = []
    var outputLanguage = ""
    var requestText: String? = nil
}

@MainActor
final class WorkspaceState: ObservableObject {
    @Published var mode: WorkspaceMode = .chat
    @Published var modelIDs: [WorkspaceMode: String] = [:]
    @Published var drafts: [WorkspaceMode: String] = [:]
    @Published var messages: [WorkspaceMode: [WorkspaceMessage]] = [:]
    @Published var errors: [WorkspaceMode: String] = [:]
    @Published var source = ""
    @Published var language = "Auto"
    @Published var responseStyle = "Code first"
    @Published var fileName = "main.txt"
    @Published var working: WorkspaceMode?
    @Published var lastGenerated: [WorkspaceMode: String] = [:]
    private var request: Task<Void, Never>?
    private var requestID: UUID?
    private var backgroundTask: UIBackgroundTaskIdentifier = .invalid
    @Published private(set) var finishedInBackground: WorkspaceMode?

    func candidates(_ models: [AIModel], for mode: WorkspaceMode) -> [AIModel] {
        models.filter { $0.isFree && mode.supports($0) }
            .sorted {
                if mode == .code || mode == .file {
                    let lhs = $0.capabilities.contains(.code), rhs = $1.capabilities.contains(.code)
                    if lhs != rhs { return lhs }
                }
                if $0.score == $1.score { return $0.name < $1.name }
                return $0.score > $1.score
            }
    }

    func choose(_ model: AIModel) {
        let target: WorkspaceMode = model.capabilities.contains(.imageGen) ? .image : model.capabilities.contains(.code) ? .code : .chat
        mode = target
        if model.isFree && target.supports(model) { modelIDs[target] = model.id }
    }

    func reset(_ mode: WorkspaceMode) {
        if working == mode { cancel() }
        messages[mode] = []
        drafts[mode] = ""
        errors[mode] = nil
        lastGenerated[mode] = nil
    }

    func cancel() {
        requestID = nil
        request?.cancel()
        request = nil
        working = nil
        endBackgroundExecution()
    }

    private func beginBackgroundExecution(id: UUID, mode: WorkspaceMode, draft: String) {
        endBackgroundExecution()
        backgroundTask = UIApplication.shared.beginBackgroundTask(withName: "ModelHub AI response") { [weak self] in
            // UIKit invokes this handler synchronously on the main thread.
            MainActor.assumeIsolated {
                guard let self, self.requestID == id else { return }
                self.errors[mode] = "iOS ended the background execution window. Return to ModelHub and retry the request."
                if (self.drafts[mode] ?? "").isEmpty { self.drafts[mode] = draft }
                self.cancel()
            }
        }
    }

    private func endBackgroundExecution() {
        let task = backgroundTask
        backgroundTask = .invalid
        if task != .invalid { UIApplication.shared.endBackgroundTask(task) }
    }

    func acknowledgeBackgroundCompletion(_ mode: WorkspaceMode) {
        if finishedInBackground == mode { finishedInBackground = nil }
    }

    func submit(model: AIModel, key: String, action: String? = nil) {
        let current = mode
        guard working == nil else { return }
        let draft = (drafts[current] ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        let original = source
        let selectedLanguage = language
        let languageHint = language == "Auto" ? "Infer the language from the user request, existing code, and filename; do not default to Python." : "Preferred language: \(language). If the user explicitly requests another language, use that instead."
        guard !draft.isEmpty || ((current == .code || current == .file) && !original.isEmpty && action != nil) else { return }
        guard !key.isEmpty else {
            errors[current] = APIError.missingKey(model.provider.rawValue).localizedDescription
            return
        }
        let instruction: String
        let shown: String
        switch current {
        case .chat, .image:
            instruction = draft
            shown = draft
        case .code:
            let command = action ?? "Help with this code"
            instruction = "\(command). \(languageHint) Do not claim to have run code. When giving replacement code, put it in a fenced code block with the correct language tag.\nRequest: \(draft)\nCurrent source:\n\(original)"
            shown = [action, draft.isEmpty ? nil : draft].compactMap { $0 }.joined(separator: " · ")
        case .file:
            instruction = "Create or revise a single text file named \(fileName). \(languageHint) Return only its complete contents. Request: \(action ?? "") \(draft)\nExisting content:\n\(original)"
            shown = [action, draft.isEmpty ? nil : draft].compactMap { $0 }.joined(separator: " · ")
        }
        var history: [(role: String, content: String)] = []
        if current == .chat || current == .code {
            history = (messages[current] ?? []).suffix(24).filter { !$0.text.isEmpty }.map { ($0.role, $0.requestText ?? $0.text) }
            let formatting = "Use readable Markdown for prose. Put each complete code sample in its own fenced code block, with an accurate language identifier (for example, luau for Roblox Luau). Never put line numbers inside the code. Keep installation steps and warnings outside the code. Follow the requested language rather than assuming Python."
            if current == .code {
                let style = responseStyle == "Code only" ? "For code-generation requests, return only the requested code block unless essential clarification or safety context is necessary." : responseStyle == "Detailed" ? "Give the code and then a useful explanation and any necessary setup." : "For code requests, lead with the complete code after at most one short sentence. Give only essential setup and a concise explanation afterwards; avoid repeating features or excessive headings. For explanation-only requests, answer directly."
                history.insert(("system", formatting + " " + style), at: 0)
            } else {
                history.insert(("system", formatting), at: 0)
            }
        }
        history.append(("user", instruction))
        messages[current, default: []].append(WorkspaceMessage(role: "user", text: shown.isEmpty ? "Review source" : shown, requestText: instruction))
        drafts[current] = ""
        errors[current] = nil
        working = current
        let id = UUID()
        requestID = id
        finishedInBackground = nil
        beginBackgroundExecution(id: id, mode: current, draft: draft)
        request = Task {
            do {
                let reply = try await ChatService.send(model: model, history: history, apiKey: key)
                guard requestID == id, !Task.isCancelled else { return }
                let output = reply.text.isEmpty && reply.images.isEmpty ? "The model returned no content." : reply.text
                messages[current, default: []].append(WorkspaceMessage(role: "assistant", text: output, modelName: model.name, images: reply.images, outputLanguage: selectedLanguage == "Auto" ? "" : selectedLanguage))
                if current == .file && !reply.text.isEmpty { lastGenerated[current] = extractCode(reply.text) ?? reply.text }
                if current == .code { lastGenerated[current] = extractCode(reply.text) }
                if UIApplication.shared.applicationState != .active { finishedInBackground = current }
            } catch {
                guard requestID == id, !Task.isCancelled else { return }
                errors[current] = error.localizedDescription
            }
            if requestID == id {
                working = nil; requestID = nil; request = nil
                endBackgroundExecution()
            }
        }
    }

    private func extractCode(_ text: String) -> String? {
        let fence = String(repeating: "\u{60}", count: 3)
        guard let first = text.range(of: fence),
              let newline = text[first.upperBound...].firstIndex(of: "\n"),
              let end = text[text.index(after: newline)...].range(of: fence) else { return nil }
        return String(text[text.index(after: newline)..<end.lowerBound]).trimmingCharacters(in: .newlines)
    }
}

@MainActor
struct UnifiedWorkspaceView: View {
    @EnvironmentObject var store: ModelStore
    @EnvironmentObject var workspace: WorkspaceState
    @Environment(\.dismiss) private var dismiss
    var embedded = false
    var modal = false
    @State private var showModels = false
    @State private var showReset = false
    @State private var exporting = false
    @State private var importing = false
    @State private var exportText = ""
    @State private var exportName = "response.txt"
    @State private var localError = ""
    @State private var pendingCode: String?
    @State private var pendingLanguage = ""
    @State private var confirmReplace = false

    private var mode: WorkspaceMode { workspace.mode }
    private var candidates: [AIModel] { workspace.candidates(store.models, for: mode) }
    private var model: AIModel? {
        candidates.first(where: { $0.id == workspace.modelIDs[mode] }) ?? candidates.first
    }
    private var thread: [WorkspaceMessage] { workspace.messages[mode] ?? [] }
    private var isEditor: Bool { mode == .code || mode == .file }
    private var draft: Binding<String> {
        Binding(get: { workspace.drafts[mode] ?? "" }, set: { workspace.drafts[mode] = $0 })
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            header
            modeBar
            modelBar
            GeometryReader { geo in
                if isEditor && geo.size.width >= 680 {
                    HStack(spacing: 10) {
                        editor.frame(maxWidth: .infinity, maxHeight: .infinity)
                        conversation.frame(maxWidth: .infinity, maxHeight: .infinity)
                    }
                } else if isEditor {
                    VStack(spacing: 8) {
                        editor.frame(height: min(245, max(120, geo.size.height * 0.43)))
                        conversation
                    }
                } else {
                    conversation
                }
            }
            composer
        }
        .onChange(of: mode) { _, value in workspace.acknowledgeBackgroundCompletion(value) }
        .padding(embedded ? 9 : 14)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .hubPanel()
        .sheet(isPresented: $showModels) {
            WorkspaceModelPicker(models: candidates, selectedID: model?.id) { chosen in
                workspace.modelIDs[mode] = chosen.id
                showModels = false
            }
        }
        .confirmationDialog("Clear this conversation?", isPresented: $showReset, titleVisibility: .visible) {
            Button("Clear conversation", role: .destructive) { workspace.reset(mode) }
        }
        .fileExporter(isPresented: $exporting, document: HubTextFile(text: exportText), contentType: .plainText, defaultFilename: exportName) { result in
            if case .failure(let error) = result { localError = error.localizedDescription }
        }
        .fileImporter(isPresented: $importing, allowedContentTypes: [.plainText, .sourceCode, .json]) { result in
            do {
                let url = try result.get()
                let access = url.startAccessingSecurityScopedResource()
                defer { if access { url.stopAccessingSecurityScopedResource() } }
                let size = try url.resourceValues(forKeys: [.fileSizeKey]).fileSize ?? 0
                guard size <= 1_000_000 else { localError = "Choose a text file smaller than 1 MB."; return }
                let data = try Data(contentsOf: url)
                guard data.count <= 1_000_000, let content = String(data: data, encoding: .utf8) else {
                    localError = "Choose a UTF-8 text or source file smaller than 1 MB."; return
                }
                workspace.source = content
                workspace.fileName = url.lastPathComponent
            } catch { localError = error.localizedDescription }
        }
        .confirmationDialog("Replace the current editor contents?", isPresented: $confirmReplace, titleVisibility: .visible) {
            Button("Replace editor", role: .destructive) {
                if let pendingCode { openCode(pendingCode, language: pendingLanguage) }
                pendingCode = nil
            }
            Button("Cancel", role: .cancel) { pendingCode = nil }
        }
        .alert("Workspace", isPresented: Binding(get: { !localError.isEmpty }, set: { if !$0 { localError = "" } })) {
            Button("OK") { localError = "" }
        } message: { Text(localError) }
    }

    private var header: some View {
        HStack(spacing: 8) {
            Image(systemName: "sparkles").foregroundStyle(Theme.accent)
            Text("Workspace").font(embedded ? .headline : .title2.bold())
            Spacer()
            if let completed = workspace.finishedInBackground {
                Button {
                    workspace.mode = completed
                    workspace.acknowledgeBackgroundCompletion(completed)
                } label: {
                    Image(systemName: "checkmark.circle.fill").foregroundStyle(.green)
                }.buttonStyle(.plain).accessibilityLabel("Background response ready")
            }
            if workspace.working != nil {
                Button { workspace.cancel() } label: { Image(systemName: "stop.circle.fill").foregroundStyle(Theme.accent) }
                    .buttonStyle(.plain).accessibilityLabel("Stop request")
            }
            if isEditor {
                Menu {
                    Picker("Response style", selection: $workspace.responseStyle) {
                        ForEach(["Code first", "Code only", "Detailed"], id: \.self) { Text($0).tag($0) }
                    }
                } label: { Image(systemName: "slider.horizontal.3") }
                .accessibilityLabel("Response style")
            }
            Button { showReset = true } label: { Image(systemName: "square.and.pencil") }
                .buttonStyle(.plain).accessibilityLabel("New conversation")
            if modal { Button("Done") { dismiss() }.font(.caption.bold()) }
        }
    }

    private var modeBar: some View {
        HStack(spacing: 4) {
            ForEach(WorkspaceMode.allCases) { item in
                Button {
                    workspace.mode = item
                } label: {
                    VStack(spacing: 4) {
                        Image(systemName: item.icon).font(.system(size: 13, weight: .semibold))
                        Text(item.rawValue).font(.caption2.weight(.semibold))
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
                    .foregroundStyle(.white)
                    .background {
                        if mode == item { RoundedRectangle(cornerRadius: 8).fill(Theme.redGradient) }
                        else { RoundedRectangle(cornerRadius: 8).fill(Theme.inset) }
                    }
                }.buttonStyle(.plain)
                    .accessibilityAddTraits(mode == item ? .isSelected : [])
            }
        }
    }

    private var modelBar: some View {
        Button { showModels = true } label: {
            HStack(spacing: 7) {
                if let model { HubProviderMark(model: model) }
                else { Image(systemName: "cpu").foregroundStyle(Theme.accent) }
                VStack(alignment: .leading, spacing: 3) {
                    Text(model?.name ?? "Choose a free model").font(.caption.bold()).lineLimit(1)
                    Text(model?.provider.rawValue ?? "No compatible model loaded").font(.caption2).foregroundStyle(.secondary)
                }
                Spacer(minLength: 2)
                if model != nil { FreeTag() }
                Image(systemName: "chevron.up.chevron.down").font(.caption2)
            }.padding(8).background(Theme.inset, in: RoundedRectangle(cornerRadius: 9))
        }.buttonStyle(.plain)
    }

    private var editor: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 7) {
                TextField("Filename", text: $workspace.fileName)
                    .font(.caption.bold()).autocorrectionDisabled().textInputAutocapitalization(.never)
                Menu {
                    ForEach(["Auto", "Roblox Luau", "Lua", "Python", "Swift", "JavaScript", "TypeScript", "HTML", "CSS", "JSON", "Markdown", "Text"], id: \.self) { lang in
                        Button(lang) { workspace.language = lang }
                    }
                } label: { Text(workspace.language).font(.caption2) }
                Button { importing = true } label: { Image(systemName: "folder") }.accessibilityLabel("Import text file")
                Button { UIPasteboard.general.string = workspace.source } label: { Image(systemName: "doc.on.doc") }.accessibilityLabel("Copy source")
                Button { export(workspace.source, name: workspace.fileName) } label: { Image(systemName: "square.and.arrow.down") }.accessibilityLabel("Export source")
            }.buttonStyle(.plain)
            TextEditor(text: $workspace.source)
                .font(.system(size: 12, design: .monospaced))
                .foregroundStyle(Color(red: 0.58, green: 0.88, blue: 0.75))
                .autocorrectionDisabled().textInputAutocapitalization(.never)
                .scrollContentBackground(.hidden)
                .padding(4)
                .background(Theme.canvas, in: RoundedRectangle(cornerRadius: 7))
            HStack {
                Text("\(workspace.source.components(separatedBy: "\n").count) lines")
                Spacer()
                Text("Text editor · no local execution")
            }.font(.caption2).foregroundStyle(.secondary)
        }.padding(8).background(Theme.inset, in: RoundedRectangle(cornerRadius: 9))
    }

    private var conversation: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 10) {
                    if thread.isEmpty { emptyState }
                    ForEach(thread) { message in bubble(message).id(message.id) }
                    if workspace.working == mode {
                        HStack { ProgressView().controlSize(.small); Text("Working… · Can continue briefly in background").font(.caption) }
                            .foregroundStyle(.secondary).id("working")
                    }
                    if let error = workspace.errors[mode] {
                        Label(error, systemImage: "exclamationmark.triangle").font(.caption).foregroundStyle(.orange)
                    }
                    if isEditor, let generated = workspace.lastGenerated[mode] {
                        Button {
                            requestOpenCode(generated, language: thread.last?.outputLanguage ?? "")
                        } label: { Label("Apply generated code to editor", systemImage: "arrow.left.doc").frame(maxWidth: .infinity) }
                        .buttonStyle(HubSecondaryStyle())
                    }
                }.padding(7)
            }
            .onChange(of: thread.count) { _, _ in
                if let last = thread.last { withAnimation { proxy.scrollTo(last.id, anchor: .bottom) } }
            }
            .onChange(of: workspace.working) { _, value in
                if value == mode { withAnimation { proxy.scrollTo("working", anchor: .bottom) } }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Theme.canvas, in: RoundedRectangle(cornerRadius: 10))
    }

    private var emptyState: some View {
        VStack(alignment: .leading, spacing: 9) {
            Image(systemName: mode.icon).font(.title).foregroundStyle(Theme.accent)
            Text(mode.subtitle).font(.subheadline.weight(.semibold))
            Text(mode == .image ? "Image availability depends on the provider's free model list." : "Pick a model and start with a prompt.").font(.caption).foregroundStyle(.secondary)
            ForEach(suggestions, id: \.self) { suggestion in
                Button { workspace.drafts[mode] = suggestion } label: {
                    HStack { Text(suggestion).multilineTextAlignment(.leading); Spacer(); Image(systemName: "arrow.up.left") }
                        .frame(maxWidth: .infinity, alignment: .leading)
                }.buttonStyle(HubSecondaryStyle())
            }
        }.padding(12).frame(maxWidth: .infinity, alignment: .leading)
    }

    private var suggestions: [String] {
        switch mode {
        case .chat: return ["Explain a difficult concept", "Help me brainstorm an app"]
        case .code: return ["Write a SwiftUI settings screen", "Explain and improve this function"]
        case .image: return ["A futuristic city at sunset", "A watercolor mountain landscape"]
        case .file: return ["Create a responsive HTML page", "Generate a project README"]
        }
    }

    private func bubble(_ message: WorkspaceMessage) -> some View {
        let user = message.role == "user"
        return VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                Image(systemName: user ? "person.crop.circle" : "sparkles").foregroundStyle(user ? .secondary : Theme.accent)
                Text(user ? "You" : message.modelName).font(.caption.bold()).lineLimit(1)
                Spacer(minLength: 0)
                if !user && !message.text.isEmpty {
                    Button { UIPasteboard.general.string = message.text } label: { Image(systemName: "doc.on.doc") }
                        .buttonStyle(.plain).accessibilityLabel("Copy response")
                    Button { export(message.text, name: "response.txt") } label: { Image(systemName: "square.and.arrow.down") }
                        .buttonStyle(.plain).accessibilityLabel("Export response")
                }
            }
            if !message.text.isEmpty {
                if user {
                    Text(message.text).font(.subheadline).textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)
                } else {
                    ReplyMarkdownView(source: message.text, fallbackLanguage: message.outputLanguage, export: { code, name in export(code, name: name) }, apply: { code, language in
                        requestOpenCode(code, language: language)
                    })
                }
            }
            ForEach(message.images, id: \.self) { GeneratedImage(source: $0) }
        }
        .padding(10)
        .background(user ? Theme.accent.opacity(0.12) : Theme.inset, in: RoundedRectangle(cornerRadius: 10))
        .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(user ? Theme.accent.opacity(0.35) : Theme.line))
    }

    private var composer: some View {
        VStack(alignment: .leading, spacing: 6) {
            if isEditor {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 5) {
                        ForEach(mode == .code ? ["Explain", "Fix", "Refactor", "Write tests"] : ["Generate", "Improve"], id: \.self) { action in
                            Button(action) { send(action: action) }.buttonStyle(HubSecondaryStyle())
                                .disabled(model == nil || workspace.working != nil || (workspace.source.isEmpty && (workspace.drafts[mode] ?? "").isEmpty))
                        }
                    }
                }
            }
            HStack(alignment: .bottom, spacing: 6) {
                TextField(mode == .image ? "Describe an image…" : isEditor ? "Describe what to change…" : "Message ModelHub…", text: draft, axis: .vertical)
                    .font(.subheadline).lineLimit(1...5)
                    .padding(10).background(Theme.inset, in: RoundedRectangle(cornerRadius: 10))
                Button { send() } label: {
                    Image(systemName: "arrow.up").font(.headline)
                }.buttonStyle(HubPrimaryStyle())
                    .disabled(model == nil || workspace.working != nil || (workspace.drafts[mode] ?? "").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    .accessibilityLabel("Send")
            }
            if let model, store.key(for: model.provider).isEmpty {
                Text("Add a \(model.provider.rawValue) API key in Settings to send requests.").font(.caption2).foregroundStyle(.orange)
            }
        }
    }

    private func requestOpenCode(_ code: String, language: String) {
        if !workspace.source.isEmpty && workspace.source != code {
            pendingCode = code
            pendingLanguage = language
            confirmReplace = true
        } else { openCode(code, language: language) }
    }

    private func openCode(_ code: String, language: String) {
        workspace.source = code
        if !language.isEmpty {
            workspace.language = ReplyParser.languageName(language)
            workspace.fileName = ReplyParser.filename(language)
        }
        workspace.mode = .code
    }

    private func send(action: String? = nil) {
        guard let model else { return }
        workspace.submit(model: model, key: store.key(for: model.provider), action: action)
    }

    private func export(_ text: String, name: String) {
        exportText = text; exportName = name.isEmpty ? "file.txt" : name; exporting = true
    }
}

struct WorkspaceModelPicker: View {
    @Environment(\.dismiss) private var dismiss
    let models: [AIModel]
    let selectedID: String?
    let select: (AIModel) -> Void
    @State private var search = ""
    @State private var provider: Provider?
    private var visible: [AIModel] {
        models.filter { model in
            (provider == nil || model.provider == provider) &&
            (search.isEmpty || model.name.localizedCaseInsensitiveContains(search) || model.modelID.localizedCaseInsensitiveContains(search))
        }
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                Picker("Provider", selection: $provider) {
                    Text("All").tag(Provider?.none)
                    ForEach(Provider.allCases) { Text($0.rawValue).tag(Provider?.some($0)) }
                }.pickerStyle(.segmented).padding()
                if visible.isEmpty {
                    ContentUnavailableView("No compatible models", systemImage: "cpu", description: Text("Try another search or refresh the catalogue."))
                } else {
                    List(visible) { model in
                        Button { select(model) } label: {
                            HStack {
                                HubCatalogueRow(model: model, selected: model.id == selectedID)
                                if model.id == selectedID { Image(systemName: "checkmark.circle.fill").foregroundStyle(Theme.accent) }
                            }
                        }.buttonStyle(.plain)
                    }.listStyle(.plain)
                }
            }
            .searchable(text: $search, prompt: "Search free models")
            .navigationTitle("Choose model")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .topBarTrailing) { Button("Done") { dismiss() } } }
        }
    }
}

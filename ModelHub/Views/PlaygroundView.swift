import SwiftUI

struct ChatMessage: Identifiable {
    let id = UUID()
    let role: String
    var text: String
    var imageURLs: [String] = []
}

struct PlaygroundView: View {
    @EnvironmentObject var store: ModelStore
    @Environment(\.dismiss) private var dismiss

    @State private var selected: AIModel?
    @State private var messages: [ChatMessage] = []
    @State private var input = ""
    @State private var sending = false
    @State private var errorText: String?
    private let modal: Bool

    init(model: AIModel? = nil, modal: Bool = false) {
        _selected = State(initialValue: model)
        self.modal = modal
    }

    private var chatModels: [AIModel] { store.ranked().filter { $0.canChat } }

    var body: some View {
        VStack(spacing: 0) {
            modelPicker
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 12) {
                        if messages.isEmpty {
                            Text("Pick a model and send a prompt. Image-capable models return generated images.")
                                .font(.footnote).foregroundStyle(.secondary).padding()
                        }
                        ForEach(messages) { m in bubble(m).id(m.id) }
                        if sending { ProgressView().padding() }
                        if let errorText { ErrorText(text: errorText) }
                    }
                    .padding()
                }
                .onChange(of: messages.count) { _, _ in
                    if let last = messages.last { withAnimation { proxy.scrollTo(last.id, anchor: .bottom) } }
                }
            }
            inputBar
        }
        .navigationTitle("Playground")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if modal { ToolbarItem(placement: .topBarLeading) { Button("Close") { dismiss() } } }
            ToolbarItem(placement: .topBarTrailing) {
                Button { messages = [] } label: { Image(systemName: "trash") }.disabled(messages.isEmpty)
            }
        }
    }

    private var modelPicker: some View {
        Menu {
            ForEach(Provider.allCases) { p in
                Section(p.rawValue) {
                    ForEach(chatModels.filter { $0.provider == p }.prefix(60)) { m in
                        Button(m.name) { selected = m }
                    }
                }
            }
        } label: {
            HStack {
                Image(systemName: selected?.provider.systemImage ?? "cpu")
                Text(selected?.name ?? "Choose a model").lineLimit(1)
                Spacer()
                Image(systemName: "chevron.up.chevron.down").font(.caption)
            }
            .padding(12)
            .background(Theme.card, in: RoundedRectangle(cornerRadius: 12))
            .padding([.horizontal, .top])
        }
    }

    private var inputBar: some View {
        HStack(spacing: 8) {
            TextField("Message…", text: $input, axis: .vertical)
                .lineLimit(1...5)
                .textFieldStyle(.roundedBorder)
            Button { Task { await send() } } label: {
                Image(systemName: "arrow.up.circle.fill").font(.system(size: 32))
            }
            .disabled(sending || selected == nil || input.trimmingCharacters(in: .whitespaces).isEmpty)
        }
        .padding()
    }

    @ViewBuilder private func bubble(_ m: ChatMessage) -> some View {
        let isUser = m.role == "user"
        VStack(alignment: .leading, spacing: 8) {
            if !m.text.isEmpty { Text(m.text).textSelection(.enabled) }
            ForEach(m.imageURLs, id: \.self) { GeneratedImage(source: $0) }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: isUser ? .trailing : .leading)
        .background(isUser ? Theme.accent.opacity(0.35) : Theme.card, in: RoundedRectangle(cornerRadius: 14))
    }

    private func send() async {
        guard let model = selected else { return }
        let prompt = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !prompt.isEmpty else { return }
        let key = store.key(for: model.provider)
        guard !key.isEmpty else { errorText = APIError.missingKey(model.provider.rawValue).localizedDescription; return }

        input = ""
        errorText = nil
        messages.append(ChatMessage(role: "user", text: prompt))
        sending = true
        defer { sending = false }
        do {
            let history = messages.filter { !$0.text.isEmpty }.map { (role: $0.role, content: $0.text) }
            let reply = try await ChatService.send(model: model, history: history, apiKey: key)
            messages.append(ChatMessage(role: "assistant", text: reply.text, imageURLs: reply.images))
        } catch {
            errorText = error.localizedDescription
        }
    }
}

private struct ErrorText: View {
    let text: String
    var body: some View {
        Label(text, systemImage: "exclamationmark.triangle.fill")
            .font(.footnote).foregroundStyle(.orange)
    }
}

import SwiftUI
import UIKit

struct ReplyBlock: Identifiable {
    enum Kind { case prose, heading, bullet, quote, code, rule }
    let id: Int
    let kind: Kind
    let text: String
    var language = ""
}

enum ReplyParser {
    static func blocks(_ source: String) -> [ReplyBlock] {
        var result: [ReplyBlock] = []
        var paragraph: [String] = []
        var code: [String] = []
        var fence: Character?
        var fenceLength = 0
        var language = ""
        func append(_ kind: ReplyBlock.Kind, _ text: String, language: String = "") {
            result.append(ReplyBlock(id: result.count, kind: kind, text: text, language: language))
        }
        func flush() {
            if !paragraph.isEmpty {
                append(.prose, paragraph.joined(separator: "\n"))
                paragraph.removeAll()
            }
        }
        for line in source.components(separatedBy: "\n") {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            let marker = trimmed.first
            let count = marker.map { char in trimmed.prefix(while: { $0 == char }).count } ?? 0
            if let active = fence {
                if marker == active && count >= fenceLength && trimmed.dropFirst(count).trimmingCharacters(in: .whitespaces).isEmpty {
                    append(.code, code.joined(separator: "\n"), language: language)
                    code.removeAll(); fence = nil
                } else { code.append(line) }
                continue
            }
            if (marker == Character("\u{60}") || marker == "~") && count >= 3 {
                flush()
                fence = marker; fenceLength = count
                language = trimmed.dropFirst(count).split(whereSeparator: \.isWhitespace).first.map(String.init) ?? ""
            } else if trimmed.isEmpty { flush() }
            else if trimmed.range(of: #"^#{1,6}\s+"#, options: .regularExpression) != nil {
                flush()
                append(.heading, trimmed.replacingOccurrences(of: #"^#{1,6}\s+"#, with: "", options: .regularExpression))
            } else if trimmed == "---" || trimmed == "***" || trimmed == "___" {
                flush(); append(.rule, "")
            } else if trimmed.hasPrefix("> ") {
                flush(); append(.quote, String(trimmed.dropFirst(2)))
            } else if trimmed.range(of: #"^([-+*]|\d+[.)])\s+"#, options: .regularExpression) != nil {
                flush(); append(.bullet, trimmed)
            } else {
                paragraph.append(line)
            }
        }
        flush()
        if fence != nil { append(.code, code.joined(separator: "\n"), language: language) }
        return result
    }

    static func languageName(_ tag: String) -> String {
        switch tag.lowercased() {
        case "lua": return "Lua"
        case "luau", "roblox", "roblox luau": return "Roblox Luau"
        case "python", "py": return "Python"
        case "js", "javascript": return "JavaScript"
        case "ts", "typescript": return "TypeScript"
        case "swift": return "Swift"
        case "html": return "HTML"
        case "css": return "CSS"
        case "json": return "JSON"
        case "sh", "bash", "shell": return "Shell"
        case "cpp", "c++": return "C++"
        case "csharp", "cs", "c#": return "C#"
        case "md", "markdown": return "Markdown"
        case "": return "Code"
        default: return tag
        }
    }

    static func filename(_ tag: String) -> String {
        switch tag.lowercased() {
        case "lua": return "script.lua"
        case "luau", "roblox", "roblox luau": return "script.luau"
        case "python", "py": return "main.py"
        case "javascript", "js": return "main.js"
        case "typescript", "ts": return "main.ts"
        case "swift": return "main.swift"
        case "html": return "index.html"
        case "css": return "style.css"
        case "json": return "data.json"
        case "sh", "bash", "shell": return "script.sh"
        case "cpp", "c++": return "main.cpp"
        case "csharp", "cs", "c#": return "Program.cs"
        case "markdown", "md": return "README.md"
        default: return "code.txt"
        }
    }

    static func inline(_ text: String) -> AttributedString {
        (try? AttributedString(markdown: text, options: .init(interpretedSyntax: .inlineOnlyPreservingWhitespace))) ?? AttributedString(text)
    }
}

enum ReplySyntax {
    static let pattern = #"(?m)(--\[\[[\s\S]*?\]\]|/\*[\s\S]*?\*/|//[^\n]*|--[^\n]*|#[^\n]*|"(?:\\.|[^"\\])*"|'(?:\\.|[^'\\])*'|\b(?:0x[0-9a-fA-F]+|\d+(?:\.\d+)?)\b|\b(?:local|function|end|then|elseif|else|if|for|while|do|repeat|until|return|nil|true|false|and|or|not|in|continue|break|type|export|def|class|import|from|as|with|try|except|raise|yield|lambda|pass|None|True|False|let|var|const|func|struct|enum|protocol|extension|guard|switch|case|default|async|await|throws|throw|public|private|static|new|this|self|print|require)\b)"#
    static let regex = try? NSRegularExpression(pattern: pattern)

    static func highlight(_ source: String) -> AttributedString {
        // Bound the highlighting work for very large model responses.
        guard source.utf16.count <= 100_000, let regex else { return AttributedString(source) }
        let ns = source as NSString
        let range = NSRange(location: 0, length: ns.length)
        let matches = regex.matches(in: source, range: range)
        var output = AttributedString()
        var offset = 0
        func append(_ r: NSRange, color: Color) {
            guard r.length > 0 else { return }
            var part = AttributedString(ns.substring(with: r))
            part.foregroundColor = color
            output.append(part)
        }
        let normal = Color(red: 0.84, green: 0.88, blue: 0.94)
        for match in matches {
            append(NSRange(location: offset, length: match.range.location - offset), color: normal)
            let token = ns.substring(with: match.range)
            let color: Color
            if token.hasPrefix("--") || token.hasPrefix("//") || token.hasPrefix("/*") || token.hasPrefix("#") {
                color = Color(red: 0.48, green: 0.67, blue: 0.47)
            } else if token.hasPrefix("\"") || token.hasPrefix("'") {
                color = Color(red: 0.94, green: 0.78, blue: 0.48)
            } else if token.first?.isNumber == true {
                color = Color(red: 0.48, green: 0.83, blue: 0.96)
            } else {
                color = Color(red: 0.96, green: 0.53, blue: 0.76)
            }
            append(match.range, color: color)
            offset = NSMaxRange(match.range)
        }
        append(NSRange(location: offset, length: ns.length - offset), color: normal)
        return output
    }
}

struct ReplyMarkdownView: View {
    let source: String
    var fallbackLanguage = ""
    let export: (String, String) -> Void
    let apply: (String, String) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            ForEach(ReplyParser.blocks(source)) { block in
                switch block.kind {
                case .heading:
                    Text(ReplyParser.inline(block.text)).font(.headline).padding(.top, 3)
                case .prose:
                    Text(ReplyParser.inline(block.text)).font(.subheadline).textSelection(.enabled)
                case .bullet:
                    bullet(block.text)
                case .quote:
                    HStack(alignment: .top, spacing: 8) {
                        Rectangle().fill(Theme.accent).frame(width: 3)
                        Text(ReplyParser.inline(block.text)).font(.subheadline).foregroundStyle(.secondary)
                    }.fixedSize(horizontal: false, vertical: true)
                case .rule:
                    Divider()
                case .code:
                    let tag = block.language.isEmpty ? fallbackLanguage : block.language
                    ReplyCodeCard(code: block.text, language: tag, export: export, apply: apply)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func bullet(_ value: String) -> some View {
        let parts = value.split(maxSplits: 1, whereSeparator: \.isWhitespace)
        let marker = parts.first.map(String.init) ?? ""
        let content = parts.count > 1 ? String(parts[1]) : ""
        return HStack(alignment: .top, spacing: 7) {
            Text(["-", "+", "*"].contains(marker) ? "•" : marker).foregroundStyle(Theme.accent)
            Text(ReplyParser.inline(content)).textSelection(.enabled)
        }.font(.subheadline)
    }
}

struct ReplyCodeCard: View {
    let code: String
    let language: String
    let export: (String, String) -> Void
    let apply: (String, String) -> Void
    @State private var expanded = false
    @State private var copied = false

    private var lineCount: Int { code.components(separatedBy: "\n").count }
    private var visible: String {
        expanded || lineCount <= 18 ? code : code.components(separatedBy: "\n").prefix(18).joined(separator: "\n")
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 6) {
                Image(systemName: "chevron.left.forwardslash.chevron.right").foregroundStyle(Theme.accent)
                Text(ReplyParser.languageName(language)).font(.caption.bold()).lineLimit(1)
                Spacer(minLength: 2)
                Button {
                    UIPasteboard.general.string = code
                    copied = true
                } label: {
                    Label(copied ? "Copied" : "Copy", systemImage: copied ? "checkmark" : "doc.on.doc")
                }.accessibilityLabel(copied ? "Copied" : "Copy code")
                Menu {
                    Button { export(code, ReplyParser.filename(language)) } label: { Label("Save code file", systemImage: "square.and.arrow.down") }
                    Button { apply(code, language) } label: { Label("Open in editor", systemImage: "square.and.pencil") }
                    ShareLink(item: code) { Label("Share code", systemImage: "square.and.arrow.up") }
                } label: { Image(systemName: "ellipsis.circle") }
                .accessibilityLabel("Code actions")
            }
            .font(.caption).buttonStyle(.plain).padding(10)
            .background(Theme.inset)
            ScrollView(.horizontal, showsIndicators: true) {
                HStack(alignment: .top, spacing: 12) {
                    Text((1...visible.components(separatedBy: "\n").count).map { String($0) }.joined(separator: "\n"))
                        .foregroundStyle(.secondary).multilineTextAlignment(.trailing)
                        .accessibilityHidden(true)
                    Text(ReplySyntax.highlight(visible))
                        .textSelection(.enabled)
                        .fixedSize(horizontal: true, vertical: false)
                }
                .font(.system(size: 12, design: .monospaced))
                .lineSpacing(3)
                .padding(10)
            }
            if lineCount > 18 {
                Button {
                    expanded.toggle()
                } label: {
                    HStack {
                        Text(expanded ? "Collapse code" : "Show all \(lineCount) lines")
                        Spacer()
                        Image(systemName: expanded ? "chevron.up" : "chevron.down")
                    }.font(.caption.weight(.semibold)).padding(10)
                }.buttonStyle(.plain).foregroundStyle(Theme.accent)
            }
        }
        .background(Color(white: 0.025))
        .clipShape(RoundedRectangle(cornerRadius: 10))
        .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(Theme.line))
    }
}

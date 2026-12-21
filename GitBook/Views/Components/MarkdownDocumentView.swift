import SwiftUI
import UIKit

/// Native lightweight Markdown renderer for repository READMEs (supports headings, fenced code blocks with copy, blockquotes & lists).
struct MarkdownDocumentView: View {
    let markdown: String
    @State private var cachedBlocks: [Block] = []

    private enum Block: Identifiable {
        case heading(id: Int, level: Int, text: String)
        case codeBlock(id: Int, language: String, code: String)
        case quote(id: Int, text: String)
        case bullet(id: Int, text: String)
        case paragraph(id: Int, text: String)

        var id: Int {
            switch self {
            case .heading(let id, _, _),
                 .codeBlock(let id, _, _),
                 .quote(let id, _),
                 .bullet(let id, _),
                 .paragraph(let id, _):
                return id
            }
        }
    }

    private static func parseBlocks(from markdown: String) -> [Block] {
        var blocks: [Block] = []
        let lines = markdown.components(separatedBy: .newlines)
        var idx = 0
        var inCode = false
        var codeLang = ""
        var codeLines: [String] = []
        var nextID = 0

        while idx < lines.count {
            let rawLine = lines[idx]
            let trimmed = rawLine.trimmingCharacters(in: .whitespaces)

            if trimmed.hasPrefix("```") {
                if inCode {
                    nextID += 1
                    blocks.append(.codeBlock(id: nextID, language: codeLang, code: codeLines.joined(separator: "\n")))
                    codeLines.removeAll()
                    codeLang = ""
                    inCode = false
                } else {
                    inCode = true
                    codeLang = String(trimmed.dropFirst(3)).trimmingCharacters(in: .whitespaces)
                }
                idx += 1
                continue
            }

            if inCode {
                codeLines.append(rawLine)
                idx += 1
                continue
            }

            if trimmed.isEmpty {
                idx += 1
                continue
            }

            if trimmed.hasPrefix("### ") {
                nextID += 1
                blocks.append(.heading(id: nextID, level: 3, text: String(trimmed.dropFirst(4))))
            } else if trimmed.hasPrefix("## ") {
                nextID += 1
                blocks.append(.heading(id: nextID, level: 2, text: String(trimmed.dropFirst(3))))
            } else if trimmed.hasPrefix("# ") {
                nextID += 1
                blocks.append(.heading(id: nextID, level: 1, text: String(trimmed.dropFirst(2))))
            } else if trimmed.hasPrefix("> ") {
                nextID += 1
                blocks.append(.quote(id: nextID, text: String(trimmed.dropFirst(2))))
            } else if trimmed.hasPrefix("- ") || trimmed.hasPrefix("* ") {
                nextID += 1
                blocks.append(.bullet(id: nextID, text: String(trimmed.dropFirst(2))))
            } else {
                nextID += 1
                blocks.append(.paragraph(id: nextID, text: trimmed))
            }
            idx += 1
        }

        if inCode && !codeLines.isEmpty {
            nextID += 1
            blocks.append(.codeBlock(id: nextID, language: codeLang, code: codeLines.joined(separator: "\n")))
        }
        return blocks
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            ForEach(cachedBlocks) { block in
                switch block {
                case .heading(_, let level, let text):
                    Text(inlineAttributed(text))
                        .font(.system(size: level == 1 ? 21 : (level == 2 ? 17.5 : 15.5), weight: .bold))
                        .foregroundStyle(GBTheme.primaryText)
                        .padding(.top, level == 1 ? 4 : 6)

                case .codeBlock(_, let lang, let code):
                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Text(lang.isEmpty ? "CODE" : lang.uppercased())
                                .font(.system(size: 10.5, weight: .semibold, design: .monospaced))
                                .foregroundStyle(GBTheme.secondaryText)
                            Spacer()
                            Button {
                                UIPasteboard.general.string = code
                                GBHaptics.success()
                            } label: {
                                Label("复制", systemImage: "doc.on.doc")
                                    .font(.system(size: 11, weight: .medium))
                                    .foregroundStyle(GBTheme.secondaryText)
                            }
                            .buttonStyle(.plain)
                        }
                        ScrollView(.horizontal, showsIndicators: false) {
                            Text(code)
                                .font(.system(size: 12.5, design: .monospaced))
                                .foregroundStyle(GBTheme.primaryText)
                                .textSelection(.enabled)
                        }
                    }
                    .padding(12)
                    .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(GBTheme.pillTrack))

                case .quote(_, let text):
                    HStack(spacing: 10) {
                        RoundedRectangle(cornerRadius: 2)
                            .fill(GBTheme.brandRed.opacity(0.75))
                            .frame(width: 3.5)
                        Text(inlineAttributed(text))
                            .font(.system(size: 14))
                            .foregroundStyle(GBTheme.secondaryText)
                    }
                    .padding(.vertical, 4)

                case .bullet(_, let text):
                    HStack(alignment: .top, spacing: 8) {
                        Circle()
                            .fill(GBTheme.brandRed)
                            .frame(width: 5, height: 5)
                            .padding(.top, 7)
                        Text(inlineAttributed(text))
                            .font(.system(size: 14.5))
                            .foregroundStyle(GBTheme.primaryText)
                            .lineSpacing(3)
                    }

                case .paragraph(_, let text):
                    Text(inlineAttributed(text))
                        .font(.system(size: 14.5))
                        .foregroundStyle(GBTheme.primaryText)
                        .lineSpacing(4)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .onAppear {
            cachedBlocks = Self.parseBlocks(from: markdown)
        }
        .onChange(of: markdown) { newMD in
            cachedBlocks = Self.parseBlocks(from: newMD)
        }
    }

    private func inlineAttributed(_ raw: String) -> AttributedString {
        if let attr = try? AttributedString(markdown: raw, options: .init(interpretedSyntax: .inlineOnlyPreservingWhitespace)) {
            return attr
        }
        return AttributedString(raw)
    }
}

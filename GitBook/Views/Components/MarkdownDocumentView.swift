import SwiftUI
import UIKit

/// Native lightweight Markdown renderer for repository READMEs (supports headings, inline images, fenced code blocks with copy, blockquotes, lists & horizontal rules).
struct MarkdownDocumentView: View {
    let markdown: String
    var baseURL: String = ""
    var owner: String = ""
    var repo: String = ""

    @State private var cachedBlocks: [Block] = []

    private enum Block: Identifiable {
        case heading(id: Int, level: Int, text: String)
        case codeBlock(id: Int, language: String, code: String)
        case image(id: Int, url: String)
        case quote(id: Int, text: String)
        case bullet(id: Int, marker: String, text: String)
        case divider(id: Int)
        case paragraph(id: Int, text: String)

        var id: Int {
            switch self {
            case .heading(let id, _, _),
                 .codeBlock(let id, _, _),
                 .image(let id, _),
                 .quote(let id, _),
                 .bullet(let id, _, _),
                 .divider(let id),
                 .paragraph(let id, _):
                return id
            }
        }
    }

    private static let orderedListRegex = try? NSRegularExpression(pattern: #"^(\d+)\.\s+(.*)$"#, options: [])

    private static func parseBlocks(from markdown: String, baseURL: String, owner: String, repo: String) -> [Block] {
        var blocks: [Block] = []
        let lines = markdown.components(separatedBy: .newlines)
        var idx = 0
        var inCode = false
        var codeLang = ""
        var codeLines: [String] = []
        var nextID = 0
        var renderedImages = 0
        let maxInlineImages = 14

        while idx < lines.count {
            let rawLine = lines[idx]
            let trimmed = rawLine.trimmingCharacters(in: .whitespaces)

            if trimmed.hasPrefix("```") || trimmed.hasPrefix("~~~") {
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

            // Skip HTML comments
            if trimmed.hasPrefix("<!--") && trimmed.hasSuffix("-->") {
                idx += 1
                continue
            }

            // Extract real screenshots/illustrations from markdown or HTML <img> lines
            if (trimmed.contains("![") || trimmed.lowercased().contains("<img")) && renderedImages < maxInlineImages {
                let rawImages = ReadmeMediaExtractor.rawImageReferences(in: trimmed)
                var emittedImage = false
                for raw in rawImages {
                    if let resolved = ReadmeMediaExtractor.resolve(raw, baseURL: baseURL, owner: owner, repo: repo),
                       !ReadmeMediaExtractor.isDecorative(resolved),
                       renderedImages < maxInlineImages {
                        nextID += 1
                        blocks.append(.image(id: nextID, url: resolved))
                        renderedImages += 1
                        emittedImage = true
                    }
                }
                let cleanedResidual = cleanLine(trimmed)
                if cleanedResidual.isEmpty || emittedImage && cleanedResidual.count < 4 {
                    idx += 1
                    continue
                }
            }

            if trimmed == "---" || trimmed == "***" || trimmed == "___" {
                nextID += 1
                blocks.append(.divider(id: nextID))
            } else if trimmed.hasPrefix("#### ") {
                nextID += 1
                blocks.append(.heading(id: nextID, level: 4, text: cleanLine(String(trimmed.dropFirst(5)))))
            } else if trimmed.hasPrefix("### ") {
                nextID += 1
                blocks.append(.heading(id: nextID, level: 3, text: cleanLine(String(trimmed.dropFirst(4)))))
            } else if trimmed.hasPrefix("## ") {
                nextID += 1
                blocks.append(.heading(id: nextID, level: 2, text: cleanLine(String(trimmed.dropFirst(3)))))
            } else if trimmed.hasPrefix("# ") {
                nextID += 1
                blocks.append(.heading(id: nextID, level: 1, text: cleanLine(String(trimmed.dropFirst(2)))))
            } else if trimmed.hasPrefix("> ") {
                let text = cleanLine(String(trimmed.dropFirst(2)))
                if !text.isEmpty {
                    nextID += 1
                    blocks.append(.quote(id: nextID, text: text))
                }
            } else if trimmed.hasPrefix("- ") || trimmed.hasPrefix("* ") || trimmed.hasPrefix("+ ") {
                let text = cleanLine(String(trimmed.dropFirst(2)))
                if !text.isEmpty {
                    nextID += 1
                    blocks.append(.bullet(id: nextID, marker: "•", text: text))
                }
            } else if let match = matchOrderedList(trimmed) {
                let text = cleanLine(match.body)
                if !text.isEmpty {
                    nextID += 1
                    blocks.append(.bullet(id: nextID, marker: "\(match.number).", text: text))
                }
            } else {
                let text = cleanLine(trimmed)
                if !text.isEmpty {
                    nextID += 1
                    blocks.append(.paragraph(id: nextID, text: text))
                }
            }
            idx += 1
        }

        if inCode && !codeLines.isEmpty {
            nextID += 1
            blocks.append(.codeBlock(id: nextID, language: codeLang, code: codeLines.joined(separator: "\n")))
        }
        return blocks
    }

    private static func matchOrderedList(_ line: String) -> (number: String, body: String)? {
        guard let regex = orderedListRegex else { return nil }
        let ns = line as NSString
        guard let match = regex.firstMatch(in: line, options: [], range: NSRange(location: 0, length: ns.length)),
              match.numberOfRanges >= 3 else { return nil }
        return (ns.substring(with: match.range(at: 1)), ns.substring(with: match.range(at: 2)))
    }

    private static func cleanLine(_ raw: String) -> String {
        var text = raw
        // Strip markdown image tags so raw URLs don't clutter prose
        if let regex = ReadmeMediaExtractor.markdownImageRegex {
            text = GBHTMLText.replace(regex, in: text, with: "")
        }
        // Strip HTML tags (e.g. <p align="center">, <td>, <br>) while preserving word boundaries
        if text.contains("<") && text.contains(">") {
            text = GBHTMLText.collapseWhitespace(GBHTMLText.stripTags(text))
        }
        text = GBHTMLText.decodeEntities(text)
        return text.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var parseSignature: String {
        "\(markdown.count)|\(baseURL)|\(markdown.prefix(64))"
    }

    var body: some View {
        LazyVStack(alignment: .leading, spacing: 12) {
            ForEach(cachedBlocks) { block in
                switch block {
                case .heading(_, let level, let text):
                    Text(inlineAttributed(text))
                        .font(.system(size: level == 1 ? 21 : (level == 2 ? 17.5 : (level == 3 ? 15.5 : 14.5)), weight: .bold))
                        .foregroundStyle(GBTheme.primaryText)
                        .padding(.top, level == 1 ? 4 : 6)

                case .image(_, let url):
                    CachedRemoteImageView(urlString: url, maxDimension: 1080, contentMode: .fit) {
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .fill(GBTheme.pillTrack)
                            .frame(height: 160)
                            .overlay {
                                ProgressView().scaleEffect(0.85)
                            }
                    }
                    .frame(maxWidth: .infinity)
                    .frame(maxHeight: 280)
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .stroke(GBTheme.hairline, lineWidth: 0.7)
                    )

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

                case .bullet(_, let marker, let text):
                    HStack(alignment: .top, spacing: 8) {
                        Text(marker)
                            .font(.system(size: 13.5, weight: .bold))
                            .foregroundStyle(GBTheme.brandRed)
                            .frame(minWidth: 14, alignment: .leading)
                        Text(inlineAttributed(text))
                            .font(.system(size: 14.5))
                            .foregroundStyle(GBTheme.primaryText)
                            .lineSpacing(3)
                    }

                case .divider:
                    Divider().overlay(GBTheme.hairline).padding(.vertical, 4)

                case .paragraph(_, let text):
                    Text(inlineAttributed(text))
                        .font(.system(size: 14.5))
                        .foregroundStyle(GBTheme.primaryText)
                        .lineSpacing(4)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .task(id: parseSignature) {
            cachedBlocks = Self.parseBlocks(from: markdown, baseURL: baseURL, owner: owner, repo: repo)
        }
    }

    private func inlineAttributed(_ raw: String) -> AttributedString {
        if let attr = try? AttributedString(markdown: raw, options: .init(interpretedSyntax: .inlineOnlyPreservingWhitespace)) {
            return attr
        }
        return AttributedString(raw)
    }
}

import SwiftUI
import UIKit

/// Native Line-Numbered Source Code Reader with word-wrap, font-size control, syntax tinting & live error retry.
struct SourceFileReaderView: View {
    let project: RepoProject
    let fileNode: RepoFileNode

    @Environment(\.dismiss) private var dismiss
    @State private var codeText: String = ""
    @State private var isLoading: Bool = false
    @State private var errorMessage: String?
    @State private var copiedToast: Bool = false
    @State private var wrapLines: Bool = false
    @State private var fontSize: CGFloat = 12.5

    private var codeLines: [String] {
        codeText.components(separatedBy: "\n")
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 6) {
                Button {
                    dismiss()
                } label: {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(GBTheme.primaryText)
                        .frame(width: 36, height: 36)
                        .background(Circle().fill(GBTheme.pillTrack))
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("返回目录")
                .accessibilityIdentifier("source_reader_back_btn")

                VStack(alignment: .leading, spacing: 1) {
                    Text(fileNode.name)
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(GBTheme.primaryText)
                        .lineLimit(1)
                    Text(fileNode.path)
                        .font(.system(size: 11))
                        .foregroundStyle(GBTheme.secondaryText)
                        .lineLimit(1)
                }

                Spacer(minLength: 4)

                Button {
                    GBHaptics.selection()
                    wrapLines.toggle()
                } label: {
                    Image(systemName: wrapLines ? "text.alignleft" : "arrow.left.and.right.text.vertical")
                        .font(.system(size: 13.5, weight: .medium))
                        .foregroundStyle(wrapLines ? GBTheme.brandRed : GBTheme.secondaryText)
                        .frame(width: 32, height: 32)
                        .background(Circle().fill(GBTheme.pillTrack))
                }
                .buttonStyle(.plain)
                .accessibilityLabel(wrapLines ? "切换为横向滚动" : "切换为自动换行")

                Button {
                    GBHaptics.selection()
                    fontSize = (fontSize >= 15.5) ? 11.0 : (fontSize + 1.5)
                } label: {
                    Text("A")
                        .font(.system(size: 13, weight: .bold, design: .rounded))
                        .foregroundStyle(GBTheme.primaryText)
                        .frame(width: 32, height: 32)
                        .background(Circle().fill(GBTheme.pillTrack))
                }
                .buttonStyle(.plain)
                .accessibilityLabel("调整代码字号")

                Button {
                    UIPasteboard.general.string = codeText
                    GBHaptics.success()
                    copiedToast = true
                } label: {
                    Label(copiedToast ? "已复制" : "复制", systemImage: copiedToast ? "checkmark" : "doc.on.doc")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(copiedToast ? .green : GBTheme.primaryText)
                        .padding(.horizontal, 10)
                        .frame(height: 32)
                        .background(Capsule().fill(GBTheme.pillTrack))
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(GBTheme.cardSurface)

            Divider().overlay(GBTheme.hairline)

            if isLoading && codeText.isEmpty {
                VStack(spacing: 10) {
                    ProgressView()
                    Text("正在从 GitHub 读取文件内容...")
                        .font(.system(size: 13.5))
                        .foregroundStyle(GBTheme.secondaryText)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if let err = errorMessage, codeText.isEmpty {
                VStack(spacing: 12) {
                    FeedNoticeBannerView(message: err, isError: true) {
                        Task { await loadContent() }
                    }
                    Spacer()
                }
                .padding(.top, 16)
                .background(GBTheme.canvasBackground)
            } else {
                GeometryReader { geo in
                    ScrollView(wrapLines ? [.vertical] : [.vertical, .horizontal]) {
                        LazyVStack(alignment: .leading, spacing: 2) {
                            ForEach(Array(codeLines.enumerated()), id: \.offset) { idx, line in
                                HStack(alignment: .top, spacing: 12) {
                                    Text("\(idx + 1)")
                                        .font(.system(size: max(10.5, fontSize - 0.5), design: .monospaced))
                                        .foregroundStyle(GBTheme.tertiaryText)
                                        .frame(width: 34, alignment: .trailing)

                                    Text(line.isEmpty ? " " : line)
                                        .font(.system(size: fontSize, design: .monospaced))
                                        .foregroundStyle(syntaxTint(for: line))
                                        .fixedSize(horizontal: !wrapLines, vertical: true)
                                        .textSelection(.enabled)
                                }
                            }
                        }
                        .padding(14)
                        .frame(minWidth: geo.size.width, minHeight: geo.size.height, alignment: .topLeading)
                    }
                    .background(GBTheme.canvasBackground)
                }
            }
        }
        .background(GBTheme.cardSurface)
        .toolbar(.hidden, for: .navigationBar)
        .task(id: fileNode.path) {
            await loadContent()
        }
    }

    private func loadContent() async {
        errorMessage = nil
        if let inline = fileNode.inlineContent, !inline.isEmpty {
            codeText = inline
        }
        isLoading = true
        do {
            let liveText = try await GitHubAPIService.shared.fetchSourceFileContent(
                owner: project.owner,
                repo: project.name,
                branch: project.defaultBranch,
                filePath: fileNode.path
            )
            if !Task.isCancelled && !liveText.isEmpty {
                codeText = liveText
            }
        } catch is CancellationError {
            // Ignored
        } catch {
            if !Task.isCancelled && codeText.isEmpty {
                errorMessage = error.localizedDescription
            }
        }
        if !Task.isCancelled {
            isLoading = false
        }
    }

    private func syntaxTint(for line: String) -> Color {
        let trimmed = line.trimmingCharacters(in: .whitespaces)
        if trimmed.hasPrefix("//") || trimmed.hasPrefix("# ") || trimmed.hasPrefix("/*") || trimmed.hasPrefix("*") || trimmed.hasPrefix("-- ") {
            return .secondary
        }
        let declarationPrefixes = [
            "import ", "from ", "export ", "package ", "use ", "#include",
            "struct ", "class ", "enum ", "protocol ", "actor ", "extension ",
            "func ", "def ", "fn ", "async ", "function ", "interface ", "type "
        ]
        if declarationPrefixes.contains(where: { trimmed.hasPrefix($0) }) {
            return GBTheme.brandRed
        }
        if trimmed.hasPrefix("@") || trimmed.hasPrefix("pub ") || trimmed.hasPrefix("public ") || trimmed.hasPrefix("private ") {
            return GBTheme.topicBlue
        }
        return GBTheme.primaryText
    }
}

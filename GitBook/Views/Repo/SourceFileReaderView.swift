import SwiftUI
import UIKit

/// Native Line-Numbered Source Code Reader when tapping any file in `源码`.
struct SourceFileReaderView: View {
    let project: RepoProject
    let fileNode: RepoFileNode

    @Environment(\.dismiss) private var dismiss
    @State private var codeText: String = ""
    @State private var isLoading: Bool = false
    @State private var copiedToast: Bool = false

    private var codeLines: [String] {
        codeText.components(separatedBy: "\n")
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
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
                .padding(.leading, 6)

                Spacer()

                Button {
                    UIPasteboard.general.string = codeText
                    GBHaptics.success()
                    copiedToast = true
                } label: {
                    Label(copiedToast ? "已复制" : "复制", systemImage: copiedToast ? "checkmark" : "doc.on.doc")
                        .font(.system(size: 12.5, weight: .semibold))
                        .foregroundStyle(copiedToast ? .green : GBTheme.primaryText)
                        .padding(.horizontal, 11)
                        .frame(height: 32)
                        .background(Capsule().fill(GBTheme.pillTrack))
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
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
            } else {
                ScrollView([.vertical, .horizontal]) {
                    LazyVStack(alignment: .leading, spacing: 2) {
                        ForEach(Array(codeLines.enumerated()), id: \.offset) { idx, line in
                            HStack(alignment: .top, spacing: 12) {
                                Text("\(idx + 1)")
                                    .font(.system(size: 12, design: .monospaced))
                                    .foregroundStyle(GBTheme.tertiaryText)
                                    .frame(width: 34, alignment: .trailing)

                                Text(line.isEmpty ? " " : line)
                                    .font(.system(size: 12.5, design: .monospaced))
                                    .foregroundStyle(syntaxTint(for: line))
                                    .textSelection(.enabled)
                            }
                        }
                    }
                    .padding(14)
                }
                .background(GBTheme.canvasBackground)
            }
        }
        .background(GBTheme.cardSurface)
        .toolbar(.hidden, for: .navigationBar)
        .task(id: fileNode.path) {
            await loadContent()
        }
    }

    private func loadContent() async {
        if let inline = fileNode.inlineContent, !inline.isEmpty {
            codeText = inline
        }
        isLoading = true
        if let liveText = try? await GitHubAPIService.shared.fetchSourceFileContent(
            owner: project.owner,
            repo: project.name,
            branch: project.defaultBranch,
            filePath: fileNode.path
        ), !Task.isCancelled, !liveText.isEmpty {
            codeText = liveText
        } else if !Task.isCancelled, codeText.isEmpty {
            codeText = "// 离线预览提示：连接网络后可直接拉取 \(project.fullName)/\(fileNode.path) 完整源码。"
        }
        if !Task.isCancelled {
            isLoading = false
        }
    }

    private func syntaxTint(for line: String) -> Color {
        let trimmed = line.trimmingCharacters(in: .whitespaces)
        if trimmed.hasPrefix("//") || trimmed.hasPrefix("#") {
            return .secondary
        }
        if trimmed.hasPrefix("import ") || trimmed.hasPrefix("struct ") || trimmed.hasPrefix("func ") || trimmed.hasPrefix("class ") || trimmed.hasPrefix("package ") {
            return GBTheme.brandRed
        }
        return GBTheme.primaryText
    }
}

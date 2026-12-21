import SwiftUI

/// Center Coral-Red `+` Tab Button Composer: Import or Recommend any GitHub `owner/repo` Card!
struct SubmitRepoSheet: View {
    @ObservedObject var catalog: CatalogCoordinator
    @ObservedObject var engagement: UserEngagementStore
    @Environment(\.dismiss) private var dismiss

    @State private var repoInput: String = ""
    @State private var customHeadline: String = ""
    @State private var customEditorial: String = ""
    @State private var selectedChannel: DiscoveryChannel = .recommended
    @State private var isFetching = false
    @State private var errorText: String?

    var body: some View {
        NavigationStack {
            Form {
                Section("GitHub 仓库地址或标识") {
                    TextField("例如 apple/swift-nio 或 https://github.com/...", text: $repoInput)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .accessibilityIdentifier("submit_repo_slug_input")
                }

                Section("精选中文导读（选填，留空自动提取）") {
                    TextField("一句话中文标题（像小红书封面标题一样直观）", text: $customHeadline)
                        .accessibilityIdentifier("submit_repo_headline_input")
                    TextEditor(text: $customEditorial)
                        .frame(minHeight: 84)
                }

                Section("归属频道") {
                    Picker("推荐分类", selection: $selectedChannel) {
                        ForEach(DiscoveryChannel.allCases) { ch in
                            Text(ch.rawValue).tag(ch)
                        }
                    }
                }

                if let err = errorText {
                    Section {
                        Text(err)
                            .font(.system(size: 13))
                            .foregroundStyle(GBTheme.brandRed)
                    }
                }

                Section {
                    Button {
                        Task { await importAndPublish() }
                    } label: {
                        HStack {
                            Spacer()
                            if isFetching {
                                ProgressView().padding(.trailing, 6)
                            }
                            Text(isFetching ? "正在获取仓库信息..." : "生成项目卡片并加入收藏")
                                .font(.system(size: 15, weight: .semibold))
                                .foregroundStyle(GBTheme.brandRed)
                            Spacer()
                        }
                    }
                    .disabled(isFetching || repoInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    .accessibilityIdentifier("submit_repo_confirm_btn")
                }
            }
            .navigationTitle("收录开源好项目")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
                }
            }
        }
    }

    private func importAndPublish() async {
        errorText = nil
        guard let parsed = GitHubAPIService.parseOwnerAndRepo(from: repoInput) else {
            errorText = "请输入合法的 owner/repo 或 https://github.com/owner/repo 链接"
            return
        }

        isFetching = true
        defer { isFetching = false }

        var project: RepoProject
        if let live = try? await GitHubAPIService.shared.fetchSingleRepository(owner: parsed.owner, repo: parsed.repo) {
            project = live
        } else {
            // Graceful offline card creation so users can add repos even offline
            project = RepoProject(
                owner: parsed.owner,
                name: parsed.repo,
                chineseHeadline: "\(parsed.repo)：值得关注的开源仓库",
                chineseEditorial: "来自 \(parsed.owner)/\(parsed.repo) 的自选收录开源项目。联网后点开可实时读取最新源码目录树、提交记录与完整 README。",
                englishDescription: "",
                stars: 100,
                starsDelta1d: 5,
                starsDelta3d: 15,
                starsDelta7d: 40,
                forks: 12,
                language: "开源",
                license: "MIT",
                defaultBranch: "main",
                hashtags: [selectedChannel.rawValue, parsed.repo],
                channels: [.recommended, selectedChannel],
                posterPreset: .dynamicPastel,
                coverHeightRatio: 0.98,
                ownerAvatarURL: nil,
                openGraphImageURL: "https://opengraph.githubassets.com/1/\(parsed.owner)/\(parsed.repo)",
                screenshots: [],
                seedRootFiles: [],
                seedTotalRootCount: nil,
                seedReadmeMarkdown: "# \(parsed.repo)\n\n收录自 `\(parsed.owner)/\(parsed.repo)`。\n",
                seedCommits: [],
                seedComments: [],
                updatedAtISO: "2026-12-21T00:00:00Z",
                isLiveFetched: false
            )
        }

        let trimmedHead = customHeadline.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmedHead.isEmpty {
            project.chineseHeadline = trimmedHead
        }
        let trimmedBody = customEditorial.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmedBody.isEmpty {
            project.chineseEditorial = trimmedBody
        }
        if !project.channels.contains(selectedChannel) {
            project.channels.append(selectedChannel)
        }

        engagement.addOrUpdateCustomProject(project)
        catalog.mergeCustomProjects(engagement.customProjects)
        GBHaptics.success()
        dismiss()
    }
}

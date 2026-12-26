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
        do {
            project = try await GitHubAPIService.shared.fetchSingleRepository(owner: parsed.owner, repo: parsed.repo)
        } catch let apiError as GitHubAPIError {
            if case .httpError(let code) = apiError, code == 404 {
                errorText = "GitHub 上未找到仓库 \(parsed.owner)/\(parsed.repo)（请检查拼写或仓库是否私有）"
                return
            }
            // Graceful offline card creation when offline or rate-limited
            project = makeOfflineCard(owner: parsed.owner, repo: parsed.repo)
        } catch {
            project = makeOfflineCard(owner: parsed.owner, repo: parsed.repo)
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

    private func makeOfflineCard(owner: String, repo: String) -> RepoProject {
        RepoProject(
            owner: owner,
            name: repo,
            chineseHeadline: "\(repo)：值得关注的开源仓库",
            chineseEditorial: "来自 \(owner)/\(repo) 的自选收录开源项目。联网后点开可实时读取最新源码目录树、提交记录与完整 README。",
            englishDescription: "",
            stars: 0,
            starsDelta1d: 0,
            starsDelta3d: 0,
            starsDelta7d: 0,
            forks: 0,
            language: "开源",
            license: "",
            defaultBranch: "",
            hashtags: [selectedChannel.rawValue, repo],
            channels: [.recommended, selectedChannel],
            posterPreset: .dynamicPastel,
            coverHeightRatio: 0.96,
            ownerAvatarURL: "https://avatars.githubusercontent.com/\(owner)?s=96",
            openGraphImageURL: "https://opengraph.githubassets.com/1/\(owner)/\(repo)",
            screenshots: [],
            seedRootFiles: [],
            seedTotalRootCount: nil,
            seedReadmeMarkdown: "# \(repo)\n\n收录自 `\(owner)/\(repo)`。\n",
            seedCommits: [],
            seedComments: [],
            updatedAtISO: "\(GBDateQuery.daysAgo(0))T00:00:00Z",
            isLiveFetched: false
        )
    }
}

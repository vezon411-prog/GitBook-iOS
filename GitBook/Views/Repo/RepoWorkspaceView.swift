import SwiftUI

/// Screen 5: 仓库直达页 (`README / 源码 / 动态` + `main /` + `21 项` + `筛选本层文件` — 1:1 exact match to f_011.png)
struct RepoWorkspaceView: View {
    let project: RepoProject
    let initialTab: RepoWorkspaceTab

    @Environment(\.dismiss) private var dismiss
    @State private var selectedTab: RepoWorkspaceTab
    @State private var directoryStack: [(title: String, path: String, nodes: [RepoFileNode])] = []
    @State private var fileFilterText: String = ""
    @State private var isLoadingFolder = false
    @State private var folderErrorHint: String?
    @State private var selectedFileNode: RepoFileNode?
    @State private var folderFetchTask: Task<Void, Never>?

    @State private var readmeMarkdown: String
    @State private var isLoadingReadme = false
    @State private var commits: [RepoCommitEvent]
    @State private var isLoadingCommits = false

    init(project: RepoProject, initialTab: RepoWorkspaceTab = .source) {
        self.project = project
        self.initialTab = initialTab
        _selectedTab = State(initialValue: initialTab)
        _readmeMarkdown = State(initialValue: project.seedReadmeMarkdown)
        _commits = State(initialValue: project.seedCommits)

        let sortedRoot = Self.sortNodes(project.seedRootFiles)
        _directoryStack = State(initialValue: [(title: project.defaultBranch, path: "", nodes: sortedRoot)])
    }

    private var currentLevel: (title: String, path: String, nodes: [RepoFileNode]) {
        directoryStack.last ?? (title: project.defaultBranch, path: "", nodes: [])
    }

    private var filteredNodes: [RepoFileNode] {
        let q = fileFilterText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let base = currentLevel.nodes
        guard !q.isEmpty else { return base }
        return base.filter { $0.name.lowercased().contains(q) }
    }

    private var displayedCountText: String {
        if directoryStack.count == 1 && fileFilterText.isEmpty,
           let seedTotal = project.seedTotalRootCount,
           currentLevel.nodes.count <= seedTotal {
            return "\(max(currentLevel.nodes.count, seedTotal)) 项"
        }
        return "\(filteredNodes.count) 项"
    }

    var body: some View {
        VStack(spacing: 0) {
            workspaceTopBar

            SegmentedPillBar(
                items: RepoWorkspaceTab.allCases,
                selection: $selectedTab,
                titleProvider: { $0.rawValue }
            )
            .padding(.horizontal, 14)
            .padding(.top, 4)
            .padding(.bottom, 12)

            switch selectedTab {
            case .source:
                sourceTreeSection
            case .readme:
                readmeSection
            case .activity:
                activityCommitsSection
            }
        }
        .background(GBTheme.cardSurface)
        .toolbar(.hidden, for: .navigationBar)
        .gbNavigationDestination(item: $selectedFileNode) { fileNode in
            SourceFileReaderView(project: project, fileNode: fileNode)
        }
        .onDisappear {
            folderFetchTask?.cancel()
        }
        .task(id: project.id) {
            await loadInitialRemoteDataIfNeeded()
        }
    }

    // MARK: - Top Bar (`<` Soft Circle Button + Centered Bold Repo Name `localsend`)

    private var workspaceTopBar: some View {
        HStack {
            Button {
                if selectedTab == .source && directoryStack.count > 1 {
                    GBHaptics.selection()
                    _ = directoryStack.popLast()
                    fileFilterText = ""
                } else {
                    dismiss()
                }
            } label: {
                Image(systemName: "chevron.left")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(GBTheme.primaryText)
                    .frame(width: 36, height: 36)
                    .background(Circle().fill(GBTheme.pillTrack.opacity(0.85)))
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("返回")
            .accessibilityIdentifier("repo_back_btn")

            Spacer()

            Text(project.name)
                .font(.system(size: 17, weight: .bold))
                .foregroundStyle(GBTheme.primaryText)
                .lineLimit(1)

            Spacer()

            if let webURL = URL(string: project.githubWebURL) {
                Link(destination: webURL) {
                    Image(systemName: "safari")
                        .font(.system(size: 16, weight: .medium))
                        .foregroundStyle(GBTheme.secondaryText)
                        .frame(width: 36, height: 36)
                }
                .accessibilityLabel("在浏览器打开 GitHub 仓库")
            } else {
                Color.clear.frame(width: 36, height: 36)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 6)
    }

    // MARK: - `源码` Directory Tree Section (Exact Match to f_011.png)

    private var sourceTreeSection: some View {
        VStack(spacing: 0) {
            // Branch + Breadcrumb + Item Count (`⑂ main /` ... `21 项`)
            HStack(spacing: 6) {
                Image(systemName: "tuningfork")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(GBTheme.primaryText)

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 4) {
                        ForEach(Array(directoryStack.enumerated()), id: \.offset) { idx, entry in
                            Button {
                                guard idx < directoryStack.count - 1 else { return }
                                GBHaptics.selection()
                                directoryStack = Array(directoryStack.prefix(idx + 1))
                                fileFilterText = ""
                            } label: {
                                Text(entry.title)
                                    .font(.system(size: 13, weight: idx == 0 ? .semibold : .medium))
                                    .foregroundStyle(idx == directoryStack.count - 1 ? GBTheme.primaryText : GBTheme.secondaryText)
                            }
                            .buttonStyle(.plain)

                            Text("/")
                                .font(.system(size: 13))
                                .foregroundStyle(GBTheme.tertiaryText)
                        }
                    }
                }

                Spacer(minLength: 8)

                if isLoadingFolder {
                    ProgressView()
                        .scaleEffect(0.75)
                }

                Text(displayedCountText)
                    .font(.system(size: 12.5))
                    .foregroundStyle(GBTheme.secondaryText)
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 10)

            // Filter Bar (`筛选本层文件`)
            HStack(spacing: 8) {
                TextField("筛选本层文件", text: $fileFilterText)
                    .font(.system(size: 14))
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                if !fileFilterText.isEmpty {
                    Button {
                        fileFilterText = ""
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: 14))
                            .foregroundStyle(GBTheme.tertiaryText)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 12)
            .frame(height: 36)
            .background(RoundedRectangle(cornerRadius: 9, style: .continuous).fill(GBTheme.pillTrack))
            .padding(.horizontal, 14)
            .padding(.bottom, 8)

            if let hint = folderErrorHint {
                Text(hint)
                    .font(.system(size: 11.5))
                    .foregroundStyle(GBTheme.secondaryText)
                    .padding(.horizontal, 16)
                    .padding(.bottom, 4)
            }

            ScrollView {
                LazyVStack(spacing: 0) {
                    if filteredNodes.isEmpty && !isLoadingFolder {
                        Text(fileFilterText.isEmpty ? "正在连接 GitHub 获取目录结构，或当前目录为空" : "未找到匹配「\(fileFilterText)」的文件")
                            .font(.system(size: 13.5))
                            .foregroundStyle(GBTheme.secondaryText)
                            .padding(.top, 48)
                    } else {
                        ForEach(filteredNodes) { node in
                            Button {
                                handleTapFileNode(node)
                            } label: {
                                HStack(spacing: 12) {
                                    if node.isDirectory {
                                        Image(systemName: "folder.fill")
                                            .font(.system(size: 17))
                                            .foregroundStyle(GBTheme.folderSkyBlue)
                                            .frame(width: 22)
                                    } else {
                                        Image(systemName: "doc.text")
                                            .font(.system(size: 16))
                                            .foregroundStyle(GBTheme.secondaryText)
                                            .frame(width: 22)
                                    }

                                    Text(node.name)
                                        .font(.system(size: 15, weight: .regular))
                                        .foregroundStyle(GBTheme.primaryText)
                                        .lineLimit(1)

                                    Spacer(minLength: 8)

                                    if !node.isDirectory && node.sizeBytes > 0 {
                                        Text(GBFormatters.formatBytes(node.sizeBytes))
                                            .font(.system(size: 12))
                                            .foregroundStyle(GBTheme.secondaryText)
                                    }

                                    Image(systemName: "chevron.right")
                                        .font(.system(size: 11.5, weight: .semibold))
                                        .foregroundStyle(GBTheme.tertiaryText)
                                }
                                .padding(.horizontal, 16)
                                .frame(height: 48)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .accessibilityIdentifier("repo_node_\(node.name)")

                            Divider()
                                .overlay(GBTheme.hairline)
                                .padding(.leading, 16)
                        }
                    }
                }
                .padding(.bottom, 24)
            }
        }
    }

    // MARK: - `README` Section

    private var readmeSection: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                if isLoadingReadme {
                    HStack(spacing: 8) {
                        ProgressView().scaleEffect(0.8)
                        Text("正在同步最新 README.md...")
                            .font(.system(size: 12.5))
                            .foregroundStyle(GBTheme.secondaryText)
                    }
                }
                MarkdownDocumentView(markdown: readmeMarkdown)
            }
            .padding(16)
        }
    }

    // MARK: - `动态` Recent Commits Section

    private var activityCommitsSection: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 0) {
                if isLoadingCommits && commits.isEmpty {
                    HStack(spacing: 8) {
                        ProgressView()
                        Text("正在拉取最近提交记录...")
                            .font(.system(size: 13.5))
                            .foregroundStyle(GBTheme.secondaryText)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.top, 48)
                } else if commits.isEmpty {
                    Text("暂无最近提交动态")
                        .font(.system(size: 14))
                        .foregroundStyle(GBTheme.secondaryText)
                        .frame(maxWidth: .infinity)
                        .padding(.top, 48)
                } else {
                    ForEach(commits) { commit in
                        VStack(alignment: .leading, spacing: 7) {
                            HStack(spacing: 8) {
                                Text(commit.shaShort)
                                    .font(.system(size: 11.5, weight: .semibold, design: .monospaced))
                                    .foregroundStyle(GBTheme.topicBlue)
                                    .padding(.horizontal, 7)
                                    .padding(.vertical, 2.5)
                                    .background(RoundedRectangle(cornerRadius: 5).fill(GBTheme.pillTrack))

                                if let tag = commit.tagBadge {
                                    Text(tag)
                                        .font(.system(size: 11, weight: .bold))
                                        .foregroundStyle(GBTheme.brandRed)
                                        .padding(.horizontal, 7)
                                        .padding(.vertical, 2.5)
                                        .background(Capsule().fill(GBTheme.brandRed.opacity(0.12)))
                                }

                                Spacer()

                                Text(commit.dateText)
                                    .font(.system(size: 12))
                                    .foregroundStyle(GBTheme.tertiaryText)
                            }

                            Text(commit.message)
                                .font(.system(size: 14.5, weight: .medium))
                                .foregroundStyle(GBTheme.primaryText)
                                .lineSpacing(2)

                            Text("提交者：\(commit.author)")
                                .font(.system(size: 12))
                                .foregroundStyle(GBTheme.secondaryText)
                        }
                        .padding(.horizontal, 16)
                        .padding(.vertical, 13)

                        Divider().overlay(GBTheme.hairline).padding(.leading, 16)
                    }
                }
            }
        }
    }

    // MARK: - Actions & Live GitHub Upgrades

    private func handleTapFileNode(_ node: RepoFileNode) {
        GBHaptics.selection()
        if node.isDirectory {
            fileFilterText = ""
            let localChildren = Self.sortNodes(node.children ?? [])
            directoryStack.append((title: node.name, path: node.path, nodes: localChildren))
            let targetIndex = directoryStack.count - 1
            folderFetchTask?.cancel()
            folderFetchTask = Task {
                await fetchLiveFolder(path: node.path, stackIndex: targetIndex)
            }
        } else {
            selectedFileNode = node
        }
    }

    private func loadInitialRemoteDataIfNeeded() async {
        // Attempt silent live upgrades for root folder (if empty), README, and Commits
        if directoryStack.first?.nodes.isEmpty == true {
            await fetchLiveFolder(path: "", stackIndex: 0)
        }

        isLoadingReadme = true
        if let liveMD = try? await GitHubAPIService.shared.fetchReadmeMarkdown(owner: project.owner, repo: project.name),
           !liveMD.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            readmeMarkdown = liveMD
        }
        isLoadingReadme = false

        isLoadingCommits = true
        if let liveCommits = try? await GitHubAPIService.shared.fetchRecentCommits(
            owner: project.owner,
            repo: project.name,
            branch: project.defaultBranch
        ), !liveCommits.isEmpty {
            commits = liveCommits
        }
        isLoadingCommits = false
    }

    private func fetchLiveFolder(path: String, stackIndex: Int) async {
        isLoadingFolder = true
        folderErrorHint = nil
        do {
            let liveNodes = try await GitHubAPIService.shared.fetchDirectoryContents(
                owner: project.owner,
                repo: project.name,
                branch: project.defaultBranch,
                subPath: path
            )
            if directoryStack.indices.contains(stackIndex), directoryStack[stackIndex].path == path {
                directoryStack[stackIndex].nodes = liveNodes
            }
        } catch {
            if directoryStack.indices.contains(stackIndex), directoryStack[stackIndex].nodes.isEmpty {
                folderErrorHint = "离线模式：该子目录需联网访问 GitHub Contents API"
            }
        }
        isLoadingFolder = false
    }

    private static func sortNodes(_ raw: [RepoFileNode]) -> [RepoFileNode] {
        raw.sorted { lhs, rhs in
            if lhs.isDirectory != rhs.isDirectory {
                return lhs.isDirectory && !rhs.isDirectory
            }
            return lhs.name.localizedStandardCompare(rhs.name) == .orderedAscending
        }
    }
}

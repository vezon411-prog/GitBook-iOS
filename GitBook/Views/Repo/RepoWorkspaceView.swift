import SwiftUI

/// Screen 5: 仓库直达页 (`README / 源码 / 动态` — 内置 README 全文翻译、源码树与动态三栏内置翻译)
struct RepoWorkspaceView: View {
    let project: RepoProject
    let initialTab: RepoWorkspaceTab
    @ObservedObject var translator: TranslationCenter

    private enum ActivitySubTab: String, CaseIterable, Identifiable {
        case commits = "提交"
        case releases = "版本"
        case issues = "议题"
        var id: String { rawValue }
    }

    @Environment(\.dismiss) private var dismiss
    @State private var selectedTab: RepoWorkspaceTab
    @State private var directoryStack: [(title: String, path: String, nodes: [RepoFileNode])] = []
    @State private var fileFilterText: String = ""
    @State private var isLoadingFolder = false
    @State private var folderErrorHint: String?
    @State private var selectedFileNode: RepoFileNode?
    @State private var folderFetchTask: Task<Void, Never>?

    @State private var readmeMarkdown: String
    @State private var translatedReadmeMarkdown: String?
    @State private var showTranslatedReadme: Bool = false
    @State private var isTranslatingReadme: Bool = false
    @State private var readmeTranslateError: String?
    @State private var readmeBaseURL: String
    @State private var isLoadingReadme = false
    @State private var readmeError: String?

    @State private var activitySubTab: ActivitySubTab = .commits
    @State private var translateActivity: Bool
    @State private var commits: [RepoCommitEvent]
    @State private var isLoadingCommits = false
    @State private var commitsError: String?

    @State private var releases: [GitHubReleaseItem] = []
    @State private var isLoadingReleases = false
    @State private var hasLoadedReleases = false
    @State private var releasesError: String?

    @State private var issues: [GitHubIssueItem] = []
    @State private var isLoadingIssues = false
    @State private var hasLoadedIssues = false
    @State private var issuesError: String?

    init(project: RepoProject, initialTab: RepoWorkspaceTab = .source, translator: TranslationCenter) {
        self.project = project
        self.initialTab = initialTab
        self.translator = translator
        _selectedTab = State(initialValue: initialTab)
        _readmeMarkdown = State(initialValue: project.seedReadmeMarkdown)
        _readmeBaseURL = State(initialValue: "https://raw.githubusercontent.com/\(project.owner)/\(project.name)/HEAD/")
        _commits = State(initialValue: project.seedCommits)
        _translateActivity = State(initialValue: translator.isAutoTranslateEnabled)

        let sortedRoot = Self.sortNodes(project.seedRootFiles)
        _directoryStack = State(initialValue: [(title: project.defaultBranchLabel, path: "", nodes: sortedRoot)])
    }

    private var currentLevel: (title: String, path: String, nodes: [RepoFileNode]) {
        directoryStack.last ?? (title: project.defaultBranchLabel, path: "", nodes: [])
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

    private var activeReadmeMarkdown: String {
        if showTranslatedReadme, let zh = translatedReadmeMarkdown, !zh.isEmpty {
            return zh
        }
        return readmeMarkdown
    }

    private var readmeNeedsTranslation: Bool {
        let sample = String(GBHTMLText.clean(readmeMarkdown).prefix(1800))
        return !sample.isEmpty && GBTextHeuristics.isMostlyLatin(sample)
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
                activitySection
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
            await loadInitialRemoteData()
        }
        .onChange(of: activitySubTab) { nextSubTab in
            Task { await loadActivitySubTabIfNeeded(nextSubTab) }
        }
        .onChange(of: translateActivity) { enabled in
            if enabled { enqueueActivityTranslations() }
        }
    }

    // MARK: - Top Bar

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

            VStack(spacing: 1) {
                Text(project.name)
                    .font(.system(size: 16.5, weight: .bold))
                    .foregroundStyle(GBTheme.primaryText)
                    .lineLimit(1)
                Text(project.owner)
                    .font(.system(size: 11))
                    .foregroundStyle(GBTheme.secondaryText)
                    .lineLimit(1)
            }

            Spacer()

            if let webURL = URL(string: project.githubWebURL) {
                Link(destination: webURL) {
                    Image(systemName: "safari")
                        .font(.system(size: 16, weight: .medium))
                        .foregroundStyle(GBTheme.secondaryText)
                        .frame(width: 44, height: 44)
                }
                .accessibilityLabel("在浏览器打开 GitHub 仓库")
            } else {
                Color.clear.frame(width: 44, height: 44)
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
    }

    // MARK: - `源码` Directory Tree Section

    private var sourceTreeSection: some View {
        VStack(spacing: 0) {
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
                    ProgressView().scaleEffect(0.75)
                }

                Text(displayedCountText)
                    .font(.system(size: 12.5))
                    .foregroundStyle(GBTheme.secondaryText)
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 10)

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
                FeedNoticeBannerView(message: hint, isError: true) {
                    let currentIdx = max(0, directoryStack.count - 1)
                    let currentPath = currentLevel.path
                    Task { await fetchLiveFolder(path: currentPath, stackIndex: currentIdx) }
                }
                .padding(.bottom, 6)
            }

            ScrollView {
                LazyVStack(spacing: 0) {
                    if filteredNodes.isEmpty && isLoadingFolder {
                        HStack(spacing: 8) {
                            ProgressView()
                            Text("正在从 GitHub 读取目录结构...")
                                .font(.system(size: 13.5))
                                .foregroundStyle(GBTheme.secondaryText)
                        }
                        .padding(.top, 52)
                    } else if filteredNodes.isEmpty {
                        Text(fileFilterText.isEmpty ? "当前目录暂无文件" : "未找到匹配「\(fileFilterText)」的文件")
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

    // MARK: - `README` Section (Inline Images + Built-In Full Chinese Translation)

    private var readmeSection: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 8) {
                    if isLoadingReadme {
                        ProgressView().scaleEffect(0.8)
                        Text("正在同步最新 README.md...")
                            .font(.system(size: 12.5))
                            .foregroundStyle(GBTheme.secondaryText)
                    } else {
                        Text(showTranslatedReadme ? "README.md · 已译为中文" : "README.md")
                            .font(.system(size: 12.5, weight: .semibold, design: .monospaced))
                            .foregroundStyle(showTranslatedReadme ? GBTheme.brandRed : GBTheme.secondaryText)
                    }

                    Spacer()

                    if !readmeMarkdown.isEmpty {
                        Button {
                            GBHaptics.selection()
                            handleReadmeTranslateTap()
                        } label: {
                            HStack(spacing: 5) {
                                if isTranslatingReadme {
                                    ProgressView().scaleEffect(0.7)
                                } else {
                                    Image(systemName: "translate")
                                        .font(.system(size: 12, weight: .semibold))
                                }
                                Text(readmeTranslateButtonTitle)
                                    .font(.system(size: 12, weight: .semibold))
                            }
                            .foregroundStyle(showTranslatedReadme ? GBTheme.primaryText : .white)
                            .padding(.horizontal, 11)
                            .padding(.vertical, 5.5)
                            .background(
                                Capsule().fill(showTranslatedReadme ? GBTheme.pillTrack : GBTheme.topicBlue)
                            )
                        }
                        .buttonStyle(.plain)
                        .disabled(isTranslatingReadme)
                        .accessibilityIdentifier("readme_translate_btn")
                    }
                }

                if let err = readmeError {
                    FeedNoticeBannerView(message: err, isError: true) {
                        Task { await loadLiveReadme() }
                    }
                }
                if let trErr = readmeTranslateError {
                    FeedNoticeBannerView(message: trErr, isError: true, retryTitle: "重试翻译") {
                        Task { await translateReadmeInline() }
                    }
                }

                MarkdownDocumentView(
                    markdown: activeReadmeMarkdown,
                    baseURL: readmeBaseURL,
                    owner: project.owner,
                    repo: project.name
                )
            }
            .padding(16)
        }
        .refreshable {
            await Task { @MainActor in
                translatedReadmeMarkdown = nil
                showTranslatedReadme = false
                await loadLiveReadme()
            }.value
        }
    }

    private var readmeTranslateButtonTitle: String {
        if isTranslatingReadme { return "全文翻译中..." }
        if showTranslatedReadme { return "查看原文" }
        return translatedReadmeMarkdown != nil ? "切回中文" : "翻译全文"
    }

    private func handleReadmeTranslateTap() {
        if showTranslatedReadme {
            showTranslatedReadme = false
            return
        }
        if translatedReadmeMarkdown != nil {
            showTranslatedReadme = true
            return
        }
        Task { await translateReadmeInline() }
    }

    private func translateReadmeInline() async {
        guard !isTranslatingReadme else { return }
        isTranslatingReadme = true
        readmeTranslateError = nil
        do {
            let translated = try await translator.translateReadme(repoID: project.id, markdown: readmeMarkdown)
            if !Task.isCancelled {
                translatedReadmeMarkdown = translated
                showTranslatedReadme = true
            }
        } catch is CancellationError {
            // Ignored
        } catch {
            if !Task.isCancelled {
                readmeTranslateError = error.localizedDescription
            }
        }
        if !Task.isCancelled { isTranslatingReadme = false }
    }

    // MARK: - `动态` Section (Commits / Releases / Issues + Built-In Translation Toggle)

    private var activitySection: some View {
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                ForEach(ActivitySubTab.allCases) { sub in
                    let active = (activitySubTab == sub)
                    Button {
                        GBHaptics.selection()
                        activitySubTab = sub
                    } label: {
                        Text(sub.rawValue)
                            .font(.system(size: 13, weight: active ? .semibold : .regular))
                            .foregroundStyle(active ? .white : GBTheme.secondaryText)
                            .padding(.horizontal, 14)
                            .frame(height: 30)
                            .background(Capsule().fill(active ? GBTheme.brandRed : GBTheme.pillTrack))
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("activity_subtab_\(sub.rawValue)")
                }

                Spacer()

                Button {
                    GBHaptics.selection()
                    translateActivity.toggle()
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "translate")
                            .font(.system(size: 11.5, weight: .semibold))
                        Text(translateActivity ? "译中" : "原文")
                            .font(.system(size: 12, weight: .semibold))
                    }
                    .foregroundStyle(translateActivity ? GBTheme.topicBlue : GBTheme.secondaryText)
                    .padding(.horizontal, 10)
                    .frame(height: 28)
                    .background(Capsule().fill(translateActivity ? GBTheme.topicBlue.opacity(0.11) : GBTheme.pillTrack))
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 10)

            Divider().overlay(GBTheme.hairline)

            switch activitySubTab {
            case .commits:
                commitsListView
            case .releases:
                releasesListView
            case .issues:
                issuesListView
            }
        }
    }

    private func translatedText(key: String, original: String) -> String {
        guard translateActivity, let zh = translator.translation(forKey: key), !zh.isEmpty else {
            return original
        }
        return zh
    }

    private var commitsListView: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 0) {
                if let err = commitsError, commits.isEmpty {
                    FeedNoticeBannerView(message: err, isError: true) {
                        Task { await loadLiveCommits() }
                    }
                    .padding(.top, 12)
                } else if isLoadingCommits && commits.isEmpty {
                    loadingRow("正在拉取最近提交记录...")
                } else if commits.isEmpty {
                    emptyRow("暂无最近提交动态")
                } else {
                    ForEach(commits) { commit in
                        let trKey = "commit:\(project.id):\(commit.id)"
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

                            Text(translatedText(key: trKey, original: commit.message))
                                .font(.system(size: 14.5, weight: .medium))
                                .foregroundStyle(GBTheme.primaryText)
                                .lineSpacing(2)

                            Text("提交者：\(commit.author)")
                                .font(.system(size: 12))
                                .foregroundStyle(GBTheme.secondaryText)
                        }
                        .padding(.horizontal, 16)
                        .padding(.vertical, 13)
                        .onAppear {
                            if translateActivity {
                                translator.requestText(key: trKey, text: commit.message)
                            }
                        }

                        Divider().overlay(GBTheme.hairline).padding(.leading, 16)
                    }
                }
            }
        }
        .refreshable {
            await Task { @MainActor in
                await loadLiveCommits()
            }.value
        }
    }

    private var releasesListView: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 0) {
                if let err = releasesError {
                    FeedNoticeBannerView(message: err, isError: true) {
                        Task { await loadLiveReleases(force: true) }
                    }
                    .padding(.top, 12)
                } else if isLoadingReleases && releases.isEmpty {
                    loadingRow("正在获取 Release 版本记录...")
                } else if releases.isEmpty {
                    emptyRow("该仓库暂无公开 Release 版本")
                } else {
                    ForEach(releases) { release in
                        let bodyKey = "rel_body:\(project.id):\(release.id)"
                        let cleanBody = release.body.map { GBHTMLText.clean($0) } ?? ""
                        let releaseContent = VStack(alignment: .leading, spacing: 7) {
                            HStack(spacing: 8) {
                                Text(release.tag_name)
                                    .font(.system(size: 12, weight: .bold, design: .monospaced))
                                    .foregroundStyle(GBTheme.brandRed)
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 3)
                                    .background(Capsule().fill(GBTheme.brandRed.opacity(0.12)))

                                if release.prerelease == true {
                                    Text("Pre-release")
                                        .font(.system(size: 10.5, weight: .semibold))
                                        .foregroundStyle(.orange)
                                        .padding(.horizontal, 7)
                                        .padding(.vertical, 2.5)
                                        .background(Capsule().fill(Color.orange.opacity(0.13)))
                                }

                                Spacer()

                                if let published = GBFormatters.relativeTime(fromISO: release.published_at) {
                                    Text(published)
                                        .font(.system(size: 12))
                                        .foregroundStyle(GBTheme.tertiaryText)
                                }
                            }

                            if let title = release.name, !title.isEmpty, title != release.tag_name {
                                Text(title)
                                    .font(.system(size: 15, weight: .semibold))
                                    .foregroundStyle(GBTheme.primaryText)
                            }

                            if !cleanBody.isEmpty {
                                Text(translatedText(key: bodyKey, original: cleanBody))
                                    .font(.system(size: 13))
                                    .foregroundStyle(GBTheme.secondaryText)
                                    .lineLimit(4)
                                    .lineSpacing(2)
                            }
                        }
                        .padding(.horizontal, 16)
                        .padding(.vertical, 13)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .onAppear {
                            if translateActivity && !cleanBody.isEmpty {
                                translator.requestText(key: bodyKey, text: String(cleanBody.prefix(380)))
                            }
                        }

                        if let url = URL(string: release.html_url) {
                            Link(destination: url) { releaseContent }
                                .buttonStyle(.plain)
                        } else {
                            releaseContent
                        }

                        Divider().overlay(GBTheme.hairline).padding(.leading, 16)
                    }
                }
            }
        }
        .refreshable {
            await Task { @MainActor in
                await loadLiveReleases(force: true)
            }.value
        }
    }

    private var issuesListView: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 0) {
                if let err = issuesError {
                    FeedNoticeBannerView(message: err, isError: true) {
                        Task { await loadLiveIssues(force: true) }
                    }
                    .padding(.top, 12)
                } else if isLoadingIssues && issues.isEmpty {
                    loadingRow("正在获取开放议题（Issues）...")
                } else if issues.isEmpty {
                    emptyRow("当前暂无开放中的 Issues")
                } else {
                    ForEach(issues) { issue in
                        let titleKey = "issue:\(project.id):\(issue.id)"
                        let row = VStack(alignment: .leading, spacing: 6) {
                            HStack(spacing: 6) {
                                Image(systemName: "smallcircle.filled.circle")
                                    .font(.system(size: 12))
                                    .foregroundStyle(Color.green)
                                Text("#\(issue.number)")
                                    .font(.system(size: 12, weight: .semibold, design: .monospaced))
                                    .foregroundStyle(GBTheme.secondaryText)
                                Spacer()
                                if issue.comments > 0 {
                                    Label("\(issue.comments)", systemImage: "bubble.right")
                                        .font(.system(size: 11.5))
                                        .foregroundStyle(GBTheme.tertiaryText)
                                }
                                if let rel = GBFormatters.relativeTime(fromISO: issue.created_at) {
                                    Text(rel)
                                        .font(.system(size: 11.5))
                                        .foregroundStyle(GBTheme.tertiaryText)
                                }
                            }

                            Text(translatedText(key: titleKey, original: issue.title))
                                .font(.system(size: 14.5, weight: .medium))
                                .foregroundStyle(GBTheme.primaryText)
                                .lineLimit(2)

                            if let author = issue.user?.login {
                                Text("发起者：@\(author)")
                                    .font(.system(size: 12))
                                    .foregroundStyle(GBTheme.secondaryText)
                            }
                        }
                        .padding(.horizontal, 16)
                        .padding(.vertical, 12)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .onAppear {
                            if translateActivity {
                                translator.requestText(key: titleKey, text: issue.title)
                            }
                        }

                        if let url = URL(string: issue.html_url) {
                            Link(destination: url) { row }
                                .buttonStyle(.plain)
                        } else {
                            row
                        }

                        Divider().overlay(GBTheme.hairline).padding(.leading, 16)
                    }
                }
            }
        }
        .refreshable {
            await Task { @MainActor in
                await loadLiveIssues(force: true)
            }.value
        }
    }

    private func enqueueActivityTranslations() {
        for commit in commits.prefix(12) {
            translator.requestText(key: "commit:\(project.id):\(commit.id)", text: commit.message)
        }
        for issue in issues.prefix(12) {
            translator.requestText(key: "issue:\(project.id):\(issue.id)", text: issue.title)
        }
    }

    private func loadingRow(_ text: String) -> some View {
        HStack(spacing: 8) {
            ProgressView()
            Text(text)
                .font(.system(size: 13.5))
                .foregroundStyle(GBTheme.secondaryText)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 52)
    }

    private func emptyRow(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 14))
            .foregroundStyle(GBTheme.secondaryText)
            .frame(maxWidth: .infinity)
            .padding(.top, 52)
    }

    // MARK: - Actions & Live GitHub Loaders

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

    private func loadInitialRemoteData() async {
        if directoryStack.first?.nodes.isEmpty == true {
            await fetchLiveFolder(path: "", stackIndex: 0)
        }
        async let readmeTask: Void = loadLiveReadme()
        async let commitsTask: Void = loadLiveCommits()
        _ = await (readmeTask, commitsTask)
    }

    private func loadLiveReadme() async {
        isLoadingReadme = true
        readmeError = nil
        do {
            let doc = try await GitHubAPIService.shared.fetchReadme(owner: project.owner, repo: project.name)
            if !Task.isCancelled && !doc.markdown.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                readmeMarkdown = doc.markdown
                readmeBaseURL = doc.baseURL
            }
        } catch is CancellationError {
            // Ignored
        } catch {
            if !Task.isCancelled && readmeMarkdown.count < 160 {
                readmeError = error.localizedDescription
            }
        }
        if !Task.isCancelled {
            isLoadingReadme = false
            // Automatically translate English READMEs inline when built-in auto-translate is enabled!
            if translator.isAutoTranslateEnabled && readmeNeedsTranslation && translatedReadmeMarkdown == nil {
                await translateReadmeInline()
            }
        }
    }

    private func loadLiveCommits() async {
        isLoadingCommits = true
        commitsError = nil
        do {
            let liveCommits = try await GitHubAPIService.shared.fetchRecentCommits(
                owner: project.owner,
                repo: project.name,
                branch: project.defaultBranch
            )
            if !Task.isCancelled && !liveCommits.isEmpty {
                commits = liveCommits
                if translateActivity { enqueueActivityTranslations() }
            }
        } catch is CancellationError {
            // Ignored
        } catch {
            if !Task.isCancelled && commits.isEmpty {
                commitsError = error.localizedDescription
            }
        }
        if !Task.isCancelled { isLoadingCommits = false }
    }

    private func loadActivitySubTabIfNeeded(_ subTab: ActivitySubTab) async {
        switch subTab {
        case .commits:
            if commits.isEmpty { await loadLiveCommits() }
        case .releases:
            await loadLiveReleases(force: false)
        case .issues:
            await loadLiveIssues(force: false)
        }
    }

    private func loadLiveReleases(force: Bool) async {
        if hasLoadedReleases && !force { return }
        isLoadingReleases = true
        releasesError = nil
        do {
            let fetched = try await GitHubAPIService.shared.fetchReleases(owner: project.owner, repo: project.name)
            if !Task.isCancelled {
                releases = fetched
                hasLoadedReleases = true
            }
        } catch is CancellationError {
            // Ignored
        } catch {
            if !Task.isCancelled { releasesError = error.localizedDescription }
        }
        if !Task.isCancelled { isLoadingReleases = false }
    }

    private func loadLiveIssues(force: Bool) async {
        if hasLoadedIssues && !force { return }
        isLoadingIssues = true
        issuesError = nil
        do {
            let fetched = try await GitHubAPIService.shared.fetchOpenIssues(owner: project.owner, repo: project.name)
            if !Task.isCancelled {
                issues = fetched
                hasLoadedIssues = true
                if translateActivity { enqueueActivityTranslations() }
            }
        } catch is CancellationError {
            // Ignored
        } catch {
            if !Task.isCancelled { issuesError = error.localizedDescription }
        }
        if !Task.isCancelled { isLoadingIssues = false }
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
            if !Task.isCancelled, directoryStack.indices.contains(stackIndex), directoryStack[stackIndex].path == path {
                directoryStack[stackIndex].nodes = liveNodes
            }
        } catch is CancellationError {
            // Ignored
        } catch {
            if !Task.isCancelled, directoryStack.indices.contains(stackIndex), directoryStack[stackIndex].nodes.isEmpty {
                folderErrorHint = error.localizedDescription
            }
        }
        if !Task.isCancelled { isLoadingFolder = false }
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

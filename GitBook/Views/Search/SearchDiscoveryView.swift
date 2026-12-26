import SwiftUI

/// Live GitHub Search Sheet with Sort, Language Filters, Paginated Infinite Scroll, Direct `owner/repo` Jump & Search History.
struct SearchDiscoveryView: View {
    @ObservedObject var catalog: CatalogCoordinator
    @ObservedObject var engagement: UserEngagementStore
    @ObservedObject var translator: TranslationCenter
    let initialQuery: String?

    @Environment(\.dismiss) private var dismiss
    @State private var searchText: String = ""
    @State private var selectedSort: SearchSort = .bestMatch
    @State private var selectedLanguage: String? = nil

    @State private var isSearchingGitHub = false
    @State private var isLoadingMore = false
    @State private var liveResults: [RepoProject] = []
    @State private var totalCount: Int = 0
    @State private var currentPage: Int = 1
    @State private var hasMore: Bool = false
    @State private var searchError: String?
    @State private var hasExecutedLiveSearch = false

    @State private var directRepoLoading = false
    @State private var translatedEnglishSuggestion: String?
    @State private var selectedProject: RepoProject?
    @State private var activeSearchTask: Task<Void, Never>?
    @State private var debounceTask: Task<Void, Never>?
    @State private var lastExecutedKey: String = ""

    private let quickHotTags = ["ai-agent", "swiftui", "local-llm", "self-hosted", "rust", "macos", "cli", "design-system"]
    private let searchLanguages = ["全部", "Swift", "Python", "TypeScript", "Go", "Rust", "C++", "Java", "Kotlin", "JavaScript"]

    private var trimmedQuery: String {
        searchText.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var directSlugCandidate: (owner: String, repo: String)? {
        GitHubAPIService.parseOwnerAndRepo(from: trimmedQuery)
    }

    private var displayedResults: [RepoProject] {
        guard !trimmedQuery.isEmpty else { return [] }
        if hasExecutedLiveSearch && !liveResults.isEmpty {
            return liveResults
        }
        let local = catalog.localSearch(query: trimmedQuery, language: selectedLanguage)
        var seen = Set(local.map(\.id))
        var merged = local
        for item in liveResults where seen.insert(item.id).inserted {
            merged.append(item)
        }
        return merged
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                // Search Header Bar
                HStack(spacing: 10) {
                    HStack(spacing: 8) {
                        Image(systemName: "magnifyingglass")
                            .font(.system(size: 15))
                            .foregroundStyle(GBTheme.secondaryText)
                        TextField("搜索全网 GitHub 项目、主题或 owner/repo", text: $searchText)
                            .font(.system(size: 14.5))
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            .submitLabel(.search)
                            .accessibilityIdentifier("search_input_field")
                            .onSubmit {
                                runLiveSearch(recordHistory: true)
                            }
                        if !searchText.isEmpty {
                            Button {
                                clearSearchState()
                            } label: {
                                Image(systemName: "xmark.circle.fill")
                                    .foregroundStyle(GBTheme.tertiaryText)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal, 12)
                    .frame(height: 38)
                    .background(Capsule().fill(GBTheme.pillTrack))

                    Button("取消") {
                        dismiss()
                    }
                    .font(.system(size: 15))
                    .foregroundStyle(GBTheme.primaryText)
                    .accessibilityIdentifier("search_cancel_btn")
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .background(GBTheme.cardSurface)

                // Sort & Language Filter Bar (visible whenever user is searching)
                if !trimmedQuery.isEmpty {
                    VStack(spacing: 8) {
                        SegmentedPillBar(
                            items: SearchSort.allCases,
                            selection: $selectedSort,
                            titleProvider: { $0.rawValue }
                        )
                        .padding(.horizontal, 12)

                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 7) {
                                ForEach(searchLanguages, id: \.self) { lang in
                                    let active = ((selectedLanguage ?? "全部") == lang)
                                    Button {
                                        GBHaptics.selection()
                                        selectedLanguage = (lang == "全部") ? nil : lang
                                        runLiveSearch(recordHistory: false)
                                    } label: {
                                        Text(lang)
                                            .font(.system(size: 12, weight: active ? .semibold : .regular))
                                            .foregroundStyle(active ? GBTheme.brandRed : GBTheme.secondaryText)
                                            .padding(.horizontal, 10)
                                            .frame(height: 27)
                                            .background(Capsule().fill(active ? GBTheme.brandRed.opacity(0.12) : GBTheme.pillTrack))
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                            .padding(.horizontal, 12)
                        }
                    }
                    .padding(.bottom, 8)
                    .background(GBTheme.cardSurface)
                }

                Divider().overlay(GBTheme.hairline)

                ScrollView {
                    VStack(alignment: .leading, spacing: 12) {
                        if trimmedQuery.isEmpty {
                            discoveryLandingSection
                        } else {
                            if let slug = directSlugCandidate {
                                directRepoQuickCard(owner: slug.owner, repo: slug.repo)
                            }

                            if let enSuggestion = translatedEnglishSuggestion,
                               enSuggestion.caseInsensitiveCompare(trimmedQuery) != .orderedSame {
                                Button {
                                    GBHaptics.selection()
                                    searchText = enSuggestion
                                    translatedEnglishSuggestion = nil
                                    runLiveSearch(recordHistory: true)
                                } label: {
                                    HStack(spacing: 6) {
                                        Image(systemName: "translate")
                                            .font(.system(size: 12.5, weight: .semibold))
                                            .foregroundStyle(GBTheme.topicBlue)
                                        Text("用英文关键词搜索全网：\(enSuggestion)")
                                            .font(.system(size: 12.5, weight: .semibold))
                                            .foregroundStyle(GBTheme.primaryText)
                                            .lineLimit(1)
                                        Spacer()
                                        Image(systemName: "arrow.right")
                                            .font(.system(size: 11.5, weight: .semibold))
                                            .foregroundStyle(GBTheme.topicBlue)
                                    }
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 9)
                                    .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(GBTheme.cardSurface))
                                    .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).stroke(GBTheme.topicBlue.opacity(0.25), lineWidth: 0.9))
                                    .padding(.horizontal, 10)
                                    .padding(.top, 8)
                                }
                                .buttonStyle(.plain)
                            }

                            if let err = searchError {
                                FeedNoticeBannerView(message: err, isError: true) {
                                    runLiveSearch(recordHistory: false)
                                }
                            }

                            // Result Count Header
                            HStack {
                                if isSearchingGitHub {
                                    HStack(spacing: 6) {
                                        ProgressView().scaleEffect(0.75)
                                        Text("正在检索全网 GitHub 仓库...")
                                            .font(.system(size: 12.5, weight: .medium))
                                            .foregroundStyle(GBTheme.secondaryText)
                                    }
                                } else if hasExecutedLiveSearch && searchError == nil {
                                    Text("GitHub 共找到 \(GBFormatters.groupedNumber(totalCount)) 个仓库")
                                        .font(.system(size: 12.5, weight: .semibold))
                                        .foregroundStyle(GBTheme.secondaryText)
                                } else {
                                    Text("本地预匹配（\(displayedResults.count)）")
                                        .font(.system(size: 12.5, weight: .semibold))
                                        .foregroundStyle(GBTheme.secondaryText)
                                }
                                Spacer()
                            }
                            .padding(.horizontal, 14)
                            .padding(.top, 8)

                            if displayedResults.isEmpty && isSearchingGitHub {
                                WaterfallSkeletonGrid()
                            } else if displayedResults.isEmpty && hasExecutedLiveSearch && searchError == nil {
                                VStack(spacing: 10) {
                                    Image(systemName: "magnifyingglass")
                                        .font(.system(size: 32))
                                        .foregroundStyle(GBTheme.tertiaryText)
                                    Text("没有找到与「\(trimmedQuery)」匹配的仓库")
                                        .font(.system(size: 14.5, weight: .semibold))
                                        .foregroundStyle(GBTheme.primaryText)
                                    Text("可以尝试换用英文关键词、放宽语言筛选，或直接输入 owner/repo")
                                        .font(.system(size: 12.5))
                                        .foregroundStyle(GBTheme.secondaryText)
                                }
                                .frame(maxWidth: .infinity)
                                .padding(.top, 56)
                            } else {
                                WaterfallMasonryGrid(
                                    projects: displayedResults,
                                    translator: translator,
                                    isLikedProvider: { engagement.isLiked($0) },
                                    onToggleLike: { proj in
                                        engagement.toggleLike(for: proj.id, snapshot: proj)
                                    },
                                    onSelectProject: { proj in
                                        engagement.recordRecentView(proj.id, snapshot: proj)
                                        selectedProject = proj
                                    },
                                    hasMore: hasMore,
                                    isLoadingMore: isLoadingMore,
                                    loadMoreError: searchError,
                                    onLoadMore: {
                                        loadMoreSearchResults()
                                    }
                                )
                            }
                        }
                    }
                }
                .background(GBTheme.canvasBackground)
            }
            .toolbar(.hidden, for: .navigationBar)
            .gbNavigationDestination(item: $selectedProject) { proj in
                ProjectDetailView(
                    projectID: proj.id,
                    fallbackProject: proj,
                    catalog: catalog,
                    engagement: engagement,
                    translator: translator,
                    onTapHashtag: { tag in
                        searchText = tag
                        runLiveSearch(recordHistory: true)
                    }
                )
            }
            .onChange(of: searchText) { newValue in
                scheduleDebouncedSearch(for: newValue)
            }
            .onChange(of: selectedSort) { _ in
                if !trimmedQuery.isEmpty {
                    runLiveSearch(recordHistory: false)
                }
            }
            .onDisappear {
                activeSearchTask?.cancel()
                debounceTask?.cancel()
            }
            .onAppear {
                if let initialQuery, !initialQuery.isEmpty, searchText.isEmpty {
                    searchText = initialQuery
                    runLiveSearch(recordHistory: true)
                }
            }
        }
    }

    // MARK: - Landing (Recent Searches + Hot Topics)

    private var discoveryLandingSection: some View {
        VStack(alignment: .leading, spacing: 18) {
            if !engagement.recentSearches.isEmpty {
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Text("最近搜索")
                            .font(.system(size: 13.5, weight: .bold))
                            .foregroundStyle(GBTheme.primaryText)
                        Spacer()
                        Button("清空") {
                            GBHaptics.selection()
                            engagement.clearRecentSearches()
                        }
                        .font(.system(size: 12.5))
                        .foregroundStyle(GBTheme.secondaryText)
                    }

                    FlowWrapLayout(horizontalSpacing: 8, verticalSpacing: 8) {
                        ForEach(engagement.recentSearches, id: \.self) { history in
                            HStack(spacing: 4) {
                                Button {
                                    GBHaptics.selection()
                                    searchText = history
                                    runLiveSearch(recordHistory: true)
                                } label: {
                                    Text(history)
                                        .font(.system(size: 13))
                                        .foregroundStyle(GBTheme.primaryText)
                                }
                                .buttonStyle(.plain)

                                Button {
                                    engagement.removeRecentSearch(history)
                                } label: {
                                    Image(systemName: "xmark")
                                        .font(.system(size: 9.5, weight: .bold))
                                        .foregroundStyle(GBTheme.tertiaryText)
                                }
                                .buttonStyle(.plain)
                            }
                            .padding(.horizontal, 11)
                            .padding(.vertical, 6)
                            .background(Capsule().fill(GBTheme.cardSurface))
                            .overlay(Capsule().stroke(GBTheme.hairline, lineWidth: 0.8))
                        }
                    }
                }
            }

            VStack(alignment: .leading, spacing: 10) {
                Text("热门开源话题")
                    .font(.system(size: 13.5, weight: .bold))
                    .foregroundStyle(GBTheme.primaryText)

                FlowWrapLayout(horizontalSpacing: 8, verticalSpacing: 8) {
                    ForEach(quickHotTags, id: \.self) { tag in
                        Button {
                            GBHaptics.selection()
                            searchText = tag
                            runLiveSearch(recordHistory: true)
                        } label: {
                            Text("#\(tag)")
                                .font(.system(size: 13, weight: .medium))
                                .foregroundStyle(GBTheme.primaryText)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 7)
                                .background(Capsule().fill(GBTheme.cardSurface))
                                .overlay(Capsule().stroke(GBTheme.hairline, lineWidth: 0.8))
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("search_hot_tag_\(tag)")
                    }
                }
            }
        }
        .padding(14)
    }

    private func directRepoQuickCard(owner: String, repo: String) -> some View {
        Button {
            Task { await openDirectRepository(owner: owner, repo: repo) }
        } label: {
            HStack(spacing: 10) {
                Image(systemName: "arrow.up.right.circle.fill")
                    .font(.system(size: 20))
                    .foregroundStyle(GBTheme.brandRed)
                VStack(alignment: .leading, spacing: 2) {
                    Text("直达仓库 \(owner)/\(repo)")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(GBTheme.primaryText)
                    Text("直接打开详情页、README 与源码目录树")
                        .font(.system(size: 12))
                        .foregroundStyle(GBTheme.secondaryText)
                }
                Spacer()
                if directRepoLoading {
                    ProgressView().scaleEffect(0.8)
                } else {
                    Image(systemName: "chevron.right")
                        .font(.system(size: 12.5, weight: .semibold))
                        .foregroundStyle(GBTheme.tertiaryText)
                }
            }
            .padding(12)
            .background(RoundedRectangle(cornerRadius: 11, style: .continuous).fill(GBTheme.cardSurface))
            .overlay(RoundedRectangle(cornerRadius: 11, style: .continuous).stroke(GBTheme.brandRed.opacity(0.25), lineWidth: 1))
            .padding(.horizontal, 10)
            .padding(.top, 10)
        }
        .buttonStyle(.plain)
        .disabled(directRepoLoading)
    }

    // MARK: - Search Execution

    private func clearSearchState() {
        debounceTask?.cancel()
        activeSearchTask?.cancel()
        searchText = ""
        liveResults = []
        totalCount = 0
        currentPage = 1
        hasMore = false
        searchError = nil
        hasExecutedLiveSearch = false
        isSearchingGitHub = false
        isLoadingMore = false
        translatedEnglishSuggestion = nil
        lastExecutedKey = ""
    }

    private func scheduleDebouncedSearch(for text: String) {
        debounceTask?.cancel()
        let q = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard q.count >= 2 else {
            if q.isEmpty { clearSearchState() }
            return
        }
        let targetKey = "\(q)|\(selectedSort.rawValue)|\(selectedLanguage ?? "")"
        guard targetKey != lastExecutedKey else { return }
        debounceTask = Task {
            try? await Task.sleep(nanoseconds: 450_000_000)
            guard !Task.isCancelled else { return }
            runLiveSearch(recordHistory: false)
        }
    }

    private func runLiveSearch(recordHistory: Bool) {
        let q = trimmedQuery
        debounceTask?.cancel()
        activeSearchTask?.cancel()
        guard !q.isEmpty else {
            clearSearchState()
            return
        }
        if recordHistory {
            engagement.recordRecentSearch(q)
        }
        let sort = selectedSort
        let lang = selectedLanguage
        lastExecutedKey = "\(q)|\(sort.rawValue)|\(lang ?? "")"
        isSearchingGitHub = true
        isLoadingMore = false
        searchError = nil
        translatedEnglishSuggestion = nil
        currentPage = 1

        if GBTextHeuristics.containsCJK(q) {
            Task {
                if let en = await BuiltInTranslatorService.shared.translateChineseQueryToEnglish(q),
                   trimmedQuery == q {
                    translatedEnglishSuggestion = en
                }
            }
        }

        activeSearchTask = Task {
            do {
                let result = try await catalog.searchGitHubLive(
                    query: q,
                    sort: sort,
                    language: lang,
                    page: 1,
                    perPage: 24
                )
                guard !Task.isCancelled, trimmedQuery == q else { return }
                liveResults = result.items
                totalCount = result.totalCount
                hasMore = result.hasMore
                hasExecutedLiveSearch = true
                isSearchingGitHub = false
            } catch is CancellationError {
                return
            } catch {
                guard !Task.isCancelled, trimmedQuery == q else { return }
                searchError = error.localizedDescription
                hasExecutedLiveSearch = true
                isSearchingGitHub = false
            }
        }
    }

    private func loadMoreSearchResults() {
        guard !isSearchingGitHub, !isLoadingMore, hasMore else { return }
        let q = trimmedQuery
        guard !q.isEmpty else { return }
        let nextPage = currentPage + 1
        let sort = selectedSort
        let lang = selectedLanguage
        isLoadingMore = true
        searchError = nil

        activeSearchTask = Task {
            do {
                let result = try await catalog.searchGitHubLive(
                    query: q,
                    sort: sort,
                    language: lang,
                    page: nextPage,
                    perPage: 24
                )
                guard !Task.isCancelled, trimmedQuery == q else { return }
                var seen = Set(liveResults.map(\.id))
                for item in result.items where seen.insert(item.id).inserted {
                    liveResults.append(item)
                }
                currentPage = nextPage
                totalCount = max(totalCount, result.totalCount)
                hasMore = result.hasMore
                isLoadingMore = false
            } catch is CancellationError {
                return
            } catch {
                guard !Task.isCancelled else { return }
                searchError = error.localizedDescription
                isLoadingMore = false
            }
        }
    }

    private func openDirectRepository(owner: String, repo: String) async {
        directRepoLoading = true
        defer { directRepoLoading = false }
        let key = "\(owner)/\(repo)".lowercased()
        if let existing = catalog.project(for: key) {
            engagement.recordRecentView(existing.id, snapshot: existing)
            selectedProject = existing
            return
        }
        do {
            let live = try await GitHubAPIService.shared.fetchSingleRepository(owner: owner, repo: repo)
            catalog.absorbLiveRepositories([live], extraChannel: nil)
            engagement.recordRecentView(live.id, snapshot: live)
            selectedProject = live
        } catch {
            searchError = error.localizedDescription
        }
    }
}

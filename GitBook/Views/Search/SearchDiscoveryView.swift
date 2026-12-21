import SwiftUI

/// Live & Curated Search Sheet (`🔍` button on top-right of Home, Trending & Favorites)
struct SearchDiscoveryView: View {
    @ObservedObject var catalog: CatalogCoordinator
    @ObservedObject var engagement: UserEngagementStore
    let initialQuery: String?

    @Environment(\.dismiss) private var dismiss
    @State private var searchText: String = ""
    @State private var isSearchingGitHub = false
    @State private var liveResults: [RepoProject] = []
    @State private var selectedProject: RepoProject?
    @State private var activeSearchTask: Task<Void, Never>?

    private let quickHotTags = ["AI", "Swift", "苹果", "效率", "设计", "Rust", "自托管", "播放器"]

    private var combinedResults: [RepoProject] {
        let local = catalog.localSearch(query: searchText)
        var seen = Set(local.map(\.id))
        var merged = local
        for item in liveResults where !seen.contains(item.id) {
            merged.append(item)
            seen.insert(item.id)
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
                        TextField("搜中文关键词、语言或 owner/repo", text: $searchText)
                            .font(.system(size: 14.5))
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            .submitLabel(.search)
                            .onSubmit {
                                scheduleLiveGitHubSearch()
                            }
                        if !searchText.isEmpty {
                            Button {
                                searchText = ""
                                liveResults = []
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

                Divider().overlay(GBTheme.hairline)

                ScrollView {
                    VStack(alignment: .leading, spacing: 12) {
                        // Hot Topic Chips
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 8) {
                                ForEach(quickHotTags, id: \.self) { tag in
                                    Button {
                                        GBHaptics.selection()
                                        searchText = tag
                                        scheduleLiveGitHubSearch()
                                    } label: {
                                        Text("#\(tag)")
                                            .font(.system(size: 12.5, weight: .medium))
                                            .foregroundStyle(GBTheme.primaryText)
                                            .padding(.horizontal, 11)
                                            .frame(minHeight: 34)
                                            .background(Capsule().fill(GBTheme.cardSurface))
                                            .overlay(Capsule().stroke(GBTheme.hairline, lineWidth: 0.8))
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                            .padding(.horizontal, 12)
                            .padding(.top, 10)
                        }

                        if !searchText.trimmingCharacters(in: .whitespaces).isEmpty {
                            HStack {
                                Text("匹配项目（\(combinedResults.count)）")
                                    .font(.system(size: 12.5, weight: .semibold))
                                    .foregroundStyle(GBTheme.secondaryText)
                                Spacer()
                                Button {
                                    scheduleLiveGitHubSearch()
                                } label: {
                                    HStack(spacing: 5) {
                                        if isSearchingGitHub {
                                            ProgressView().scaleEffect(0.7)
                                        }
                                        Text(isSearchingGitHub ? "GitHub 检索中..." : "直连 GitHub 扩展搜索")
                                            .font(.system(size: 12, weight: .semibold))
                                            .foregroundStyle(GBTheme.brandRed)
                                    }
                                }
                                .buttonStyle(.plain)
                                .disabled(isSearchingGitHub)
                            }
                            .padding(.horizontal, 14)
                        }

                        WaterfallMasonryGrid(
                            projects: combinedResults,
                            isLikedProvider: { engagement.isLiked($0) },
                            onToggleLike: { proj in
                                engagement.toggleLike(for: proj.id, snapshot: proj)
                            },
                            onSelectProject: { proj in
                                engagement.recordRecentView(proj.id, snapshot: proj)
                                selectedProject = proj
                            }
                        )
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
                    onTapHashtag: { tag in
                        searchText = tag
                        scheduleLiveGitHubSearch()
                    }
                )
            }
            .onDisappear {
                activeSearchTask?.cancel()
            }
            .onAppear {
                if let initialQuery, !initialQuery.isEmpty, searchText.isEmpty {
                    searchText = initialQuery
                }
            }
        }
    }

    private func scheduleLiveGitHubSearch() {
        let q = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        activeSearchTask?.cancel()
        guard !q.isEmpty else {
            liveResults = []
            isSearchingGitHub = false
            return
        }
        isSearchingGitHub = true
        activeSearchTask = Task {
            let fetched = await catalog.searchGitHubLive(query: q)
            guard !Task.isCancelled else { return }
            let currentQ = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
            if currentQ == q {
                liveResults = fetched
                isSearchingGitHub = false
            }
        }
    }
}

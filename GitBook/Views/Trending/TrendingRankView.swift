import SwiftUI

/// Screen 2: 热榜 (`总榜 / 1 天 / 3 天 / 7 天 / 最新` + 语言快捷筛选 + 真实 GitHub Trending 实时无限分页)
struct TrendingRankView: View {
    @ObservedObject var catalog: CatalogCoordinator
    @ObservedObject var engagement: UserEngagementStore
    let translator: TranslationCenter
    @Binding var selectedPeriod: TrendingPeriod
    var reselectTrigger: Int = 0
    let onOpenSideMenu: () -> Void
    let onOpenSearch: (String?) -> Void

    @State private var selectedProject: RepoProject?

    private let quickLanguages = ["全部", "Swift", "Python", "TypeScript", "Go", "Rust", "C++", "Java", "Kotlin", "Dart", "Shell"]

    private var activeFeedKey: String {
        catalog.trendingFeedKey(period: selectedPeriod)
    }

    var body: some View {
        let feedKey = activeFeedKey
        let state = catalog.feedState(for: feedKey)
        let rankedProjects = catalog.projectsForTrending(period: selectedPeriod)

        VStack(spacing: 0) {
            topHeaderBar

            SegmentedPillBar(
                items: TrendingPeriod.allCases,
                selection: $selectedPeriod,
                titleProvider: { $0.rawValue }
            )
            .padding(.horizontal, 12)
            .padding(.top, 4)
            .padding(.bottom, 8)
            .background(GBTheme.cardSurface)

            languageQuickBar

            Divider().overlay(GBTheme.hairline)

            ScrollViewReader { scrollProxy in
                ScrollView {
                    Color.clear.frame(height: 0).id("trending_feed_top_anchor")

                    if state.isRefreshing {
                        HStack(spacing: 7) {
                            ProgressView().scaleEffect(0.75)
                            Text("正在刷新 GitHub 实时榜单...")
                                .font(.system(size: 12, weight: .medium))
                                .foregroundStyle(GBTheme.secondaryText)
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(Capsule().fill(GBTheme.cardSurface))
                        .overlay(Capsule().stroke(GBTheme.hairline, lineWidth: 0.7))
                        .padding(.top, 8)
                    }

                    if let err = state.errorMessage {
                        FeedNoticeBannerView(
                            message: rankedProjects.isEmpty ? err : "\(err)（当前展示缓存榜单）",
                            isError: true
                        ) {
                            Task { await catalog.refreshTrending(period: selectedPeriod) }
                        }
                    } else if let notice = state.statusNotice, !state.isRefreshing {
                        FeedNoticeBannerView(message: notice, isError: false)
                    }

                    if rankedProjects.isEmpty && (state.isLoading || !state.hasLoadedLive) {
                        WaterfallSkeletonGrid()
                    } else if rankedProjects.isEmpty {
                        VStack(spacing: 12) {
                            Image(systemName: "flame")
                                .font(.system(size: 36))
                                .foregroundStyle(GBTheme.tertiaryText)
                            Text("该语言下暂无上榜项目")
                                .font(.system(size: 15, weight: .semibold))
                                .foregroundStyle(GBTheme.primaryText)
                            Button {
                                GBHaptics.selection()
                                catalog.selectedLanguageFilter = nil
                            } label: {
                                Text("查看全部语言热榜")
                                    .font(.system(size: 13.5, weight: .semibold))
                                    .foregroundStyle(.white)
                                    .padding(.horizontal, 18)
                                    .padding(.vertical, 9)
                                    .background(Capsule().fill(GBTheme.brandRed))
                            }
                            .buttonStyle(.plain)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.top, 72)
                    } else {
                        WaterfallMasonryGrid(
                            projects: rankedProjects,
                            translator: translator,
                            isLikedProvider: { engagement.isLiked($0) },
                            onToggleLike: { proj in
                                engagement.toggleLike(for: proj.id, snapshot: proj)
                            },
                            onSelectProject: { proj in
                                engagement.recordRecentView(proj.id, snapshot: proj)
                                selectedProject = proj
                            },
                            hasMore: state.hasMore,
                            isLoadingMore: state.isLoadingMore,
                            loadMoreError: state.errorMessage,
                            onLoadMore: {
                                Task { await catalog.loadMoreTrending(period: selectedPeriod) }
                            }
                        )
                    }
                }
                .background(GBTheme.canvasBackground)
                .refreshable {
                    GBHaptics.impact(.light)
                    await Task { @MainActor in
                        await catalog.refreshTrending(period: selectedPeriod)
                    }.value
                }
                .onChange(of: reselectTrigger) { _ in
                    withAnimation(.easeOut(duration: 0.25)) {
                        scrollProxy.scrollTo("trending_feed_top_anchor", anchor: .top)
                    }
                    Task { await catalog.refreshTrending(period: selectedPeriod) }
                }
            }
        }
        .background(GBTheme.cardSurface)
        .toolbar(.hidden, for: .navigationBar)
        .task(id: feedKey) {
            await catalog.loadTrendingIfNeeded(period: selectedPeriod)
        }
        .gbNavigationDestination(item: $selectedProject) { proj in
            ProjectDetailView(
                projectID: proj.id,
                fallbackProject: proj,
                catalog: catalog,
                engagement: engagement,
                translator: translator,
                onTapHashtag: { tag in
                    onOpenSearch(tag)
                }
            )
        }
    }

    private var topHeaderBar: some View {
        ZStack {
            Text("热榜")
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(GBTheme.primaryText)

            HStack(spacing: 0) {
                Button(action: onOpenSideMenu) {
                    Image(systemName: "line.3.horizontal")
                        .font(.system(size: 19, weight: .medium))
                        .foregroundStyle(GBTheme.primaryText)
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("侧边筛选菜单")

                Spacer()

                BuiltInTranslateToggleButton(translator: translator)

                Button {
                    onOpenSearch(nil)
                } label: {
                    Image(systemName: "magnifyingglass")
                        .font(.system(size: 18, weight: .medium))
                        .foregroundStyle(GBTheme.primaryText)
                        .frame(width: 40, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("搜索开源热榜")
            }
        }
        .padding(.horizontal, 8)
        .background(GBTheme.cardSurface)
    }

    private var languageQuickBar: some View {
        let activeLang = catalog.selectedLanguageFilter ?? "全部"
        return ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 7) {
                ForEach(quickLanguages, id: \.self) { lang in
                    let isSelected = (activeLang.caseInsensitiveCompare(lang) == .orderedSame)
                    Button {
                        GBHaptics.selection()
                        catalog.selectedLanguageFilter = (lang == "全部") ? nil : lang
                    } label: {
                        Text(lang)
                            .font(.system(size: 12, weight: isSelected ? .semibold : .regular))
                            .foregroundStyle(isSelected ? GBTheme.brandRed : GBTheme.secondaryText)
                            .padding(.horizontal, 11)
                            .frame(height: 28)
                            .background(
                                Capsule().fill(isSelected ? GBTheme.brandRed.opacity(0.12) : GBTheme.pillTrack)
                            )
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("trending_lang_\(lang)")
                }
            }
            .padding(.horizontal, 12)
            .padding(.bottom, 9)
        }
        .background(GBTheme.cardSurface)
    }
}

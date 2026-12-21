import SwiftUI

/// Screen 2: 热榜 (`总榜 / 1 天 / 3 天 / 7 天 / 最新` — exact match to f_013.png)
struct TrendingRankView: View {
    @ObservedObject var catalog: CatalogCoordinator
    @ObservedObject var engagement: UserEngagementStore
    let onOpenSideMenu: () -> Void
    let onOpenSearch: (String?) -> Void

    @State private var selectedPeriod: TrendingPeriod = .allTime
    @State private var selectedProject: RepoProject?

    var body: some View {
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
            .padding(.bottom, 10)
            .background(GBTheme.cardSurface)

            Divider().overlay(GBTheme.hairline)

            ScrollView {
                WaterfallMasonryGrid(
                    projects: rankedProjects,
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
            .background(GBTheme.canvasBackground)
            .refreshable {
                await catalog.refreshLiveTrending(period: selectedPeriod)
            }
        }
        .background(GBTheme.cardSurface)
        .toolbar(.hidden, for: .navigationBar)
        .gbNavigationDestination(item: $selectedProject) { proj in
            ProjectDetailView(
                projectID: proj.id,
                fallbackProject: proj,
                catalog: catalog,
                engagement: engagement,
                onTapHashtag: { tag in
                    onOpenSearch(tag)
                }
            )
        }
    }

    private var topHeaderBar: some View {
        HStack {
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

            Text("热榜")
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(GBTheme.primaryText)

            Spacer()

            Button {
                onOpenSearch(nil)
            } label: {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 18, weight: .medium))
                    .foregroundStyle(GBTheme.primaryText)
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("搜索开源热榜")
        }
        .padding(.horizontal, 8)
        .background(GBTheme.cardSurface)
    }
}

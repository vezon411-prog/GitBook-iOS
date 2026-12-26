import SwiftUI

/// Root 5-Item Xiaohongshu Shell (`首页` · `热榜` · Coral-Red `[+]` · `收藏` · `我的`)
/// Uses single active NavigationStack + preserved per-tab state to guarantee zero duplicate accessibility trees & 120Hz memory efficiency.
struct RootTabShellView: View {
    @ObservedObject var catalog: CatalogCoordinator
    @ObservedObject var engagement: UserEngagementStore
    @ObservedObject var translator: TranslationCenter

    @State private var activeTab: AppRootTab = .home
    @State private var homeTopTab: HomeTopFeedTab = .discover
    @State private var homeChannel: DiscoveryChannel = .recommended
    @State private var trendingPeriod: TrendingPeriod = .oneDay
    @State private var favoritesBucket: CollectionBucket = .bookmarked

    @State private var showingSubmitSheet = false
    @State private var showingSideMenu = false
    @State private var activeSearchRoute: SearchRoute?
    @State private var homeReselectTrigger: Int = 0
    @State private var trendingReselectTrigger: Int = 0

    private struct SearchRoute: Identifiable {
        let id = UUID()
        let initialQuery: String?
    }

    var body: some View {
        Group {
            switch activeTab {
            case .home:
                NavigationStack {
                    HomeFeedView(
                        catalog: catalog,
                        engagement: engagement,
                        translator: translator,
                        selectedTopTab: $homeTopTab,
                        selectedChannel: $homeChannel,
                        reselectTrigger: homeReselectTrigger,
                        onOpenSideMenu: { showingSideMenu = true },
                        onOpenSearch: { q in activeSearchRoute = SearchRoute(initialQuery: q) }
                    )
                    .safeAreaInset(edge: .bottom, spacing: 0) {
                        bottomTabBar
                    }
                }

            case .trending:
                NavigationStack {
                    TrendingRankView(
                        catalog: catalog,
                        engagement: engagement,
                        translator: translator,
                        selectedPeriod: $trendingPeriod,
                        reselectTrigger: trendingReselectTrigger,
                        onOpenSideMenu: { showingSideMenu = true },
                        onOpenSearch: { q in activeSearchRoute = SearchRoute(initialQuery: q) }
                    )
                    .safeAreaInset(edge: .bottom, spacing: 0) {
                        bottomTabBar
                    }
                }

            case .favorites:
                NavigationStack {
                    FavoritesView(
                        catalog: catalog,
                        engagement: engagement,
                        translator: translator,
                        selectedBucket: $favoritesBucket,
                        onOpenSideMenu: { showingSideMenu = true },
                        onOpenSearch: { q in activeSearchRoute = SearchRoute(initialQuery: q) }
                    )
                    .safeAreaInset(edge: .bottom, spacing: 0) {
                        bottomTabBar
                    }
                }

            case .profile:
                NavigationStack {
                    ProfileView(
                        catalog: catalog,
                        engagement: engagement,
                        translator: translator,
                        onOpenSearch: { q in activeSearchRoute = SearchRoute(initialQuery: q) }
                    )
                    .safeAreaInset(edge: .bottom, spacing: 0) {
                        bottomTabBar
                    }
                }
            }
        }
        .sheet(isPresented: $showingSubmitSheet) {
            SubmitRepoSheet(catalog: catalog, engagement: engagement)
        }
        .sheet(isPresented: $showingSideMenu) {
            SideMenuSheet(catalog: catalog, engagement: engagement)
                .presentationDetents([.medium, .large])
        }
        .fullScreenCover(item: $activeSearchRoute) { route in
            SearchDiscoveryView(
                catalog: catalog,
                engagement: engagement,
                translator: translator,
                initialQuery: route.initialQuery
            )
        }
        .onAppear {
            catalog.hydratePersistedProjects(from: engagement)
        }
    }

    // MARK: - Exact 5-Item Xiaohongshu Bottom Bar

    private var bottomTabBar: some View {
        VStack(spacing: 0) {
            Divider().overlay(GBTheme.hairline)

            HStack(spacing: 0) {
                tabButton(tab: .home, icon: "house", activeIcon: "house.fill")
                tabButton(tab: .trending, icon: "flame", activeIcon: "flame.fill")

                // Center Coral-Red Rounded-Rectangle `+` Button
                Button {
                    GBHaptics.impact(.medium)
                    showingSubmitSheet = true
                } label: {
                    ZStack {
                        RoundedRectangle(cornerRadius: 11, style: .continuous)
                            .fill(GBTheme.brandRed)
                            .frame(width: 46, height: 33)
                        Image(systemName: "plus")
                            .font(.system(size: 17, weight: .semibold))
                            .foregroundStyle(.white)
                    }
                    .frame(maxWidth: .infinity)
                    .frame(height: 49)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("收录或推荐开源项目")
                .accessibilityIdentifier("tab_center_plus_btn")

                tabButton(tab: .favorites, icon: "bookmark", activeIcon: "bookmark.fill")
                tabButton(tab: .profile, icon: "person", activeIcon: "person.fill")
            }
            .padding(.horizontal, 4)
            .background(GBTheme.cardSurface)
        }
        .background(GBTheme.cardSurface.ignoresSafeArea(edges: .bottom))
    }

    private func tabButton(tab: AppRootTab, icon: String, activeIcon: String) -> some View {
        let selected = (activeTab == tab)
        return Button {
            if activeTab == tab {
                // Xiaohongshu signature UX: tapping active Home/Trending tab scrolls back to top & refreshes a new batch!
                GBHaptics.impact(.light)
                if tab == .home { homeReselectTrigger &+= 1 }
                if tab == .trending { trendingReselectTrigger &+= 1 }
                return
            }
            GBHaptics.selection()
            activeTab = tab
        } label: {
            VStack(spacing: 3) {
                Image(systemName: selected ? activeIcon : icon)
                    .font(.system(size: 19, weight: selected ? .semibold : .regular))
                Text(tab.rawValue)
                    .font(.system(size: 10.5, weight: selected ? .semibold : .regular))
            }
            .foregroundStyle(selected ? GBTheme.brandRed : GBTheme.primaryText.opacity(0.75))
            .frame(maxWidth: .infinity)
            .frame(height: 49)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(tab.rawValue)
        .accessibilityAddTraits(selected ? [.isSelected] : [])
        .accessibilityIdentifier("tab_btn_\(tab.rawValue)")
    }
}

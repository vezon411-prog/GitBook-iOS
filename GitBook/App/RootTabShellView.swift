import SwiftUI

/// Root 5-Item Xiaohongshu Shell (`首页` · `热榜` · Coral-Red `[+]` · `收藏` · `我的`)
struct RootTabShellView: View {
    @ObservedObject var catalog: CatalogCoordinator
    @ObservedObject var engagement: UserEngagementStore

    @State private var activeTab: AppRootTab = .home
    @State private var visitedTabs: Set<AppRootTab> = [.home]
    @State private var showingSubmitSheet = false
    @State private var showingSideMenu = false
    @State private var activeSearchRoute: SearchRoute?

    private struct SearchRoute: Identifiable {
        let id = UUID()
        let initialQuery: String?
    }

    var body: some View {
        ZStack {
            NavigationStack {
                HomeFeedView(
                    catalog: catalog,
                    engagement: engagement,
                    onOpenSideMenu: { showingSideMenu = true },
                    onOpenSearch: { q in activeSearchRoute = SearchRoute(initialQuery: q) }
                )
                .safeAreaInset(edge: .bottom, spacing: 0) {
                    bottomTabBar
                }
            }
            .opacity(activeTab == .home ? 1 : 0)
            .allowsHitTesting(activeTab == .home)
            .accessibilityHidden(activeTab != .home)

            if visitedTabs.contains(.trending) {
                NavigationStack {
                    TrendingRankView(
                        catalog: catalog,
                        engagement: engagement,
                        onOpenSideMenu: { showingSideMenu = true },
                        onOpenSearch: { q in activeSearchRoute = SearchRoute(initialQuery: q) }
                    )
                    .safeAreaInset(edge: .bottom, spacing: 0) {
                        bottomTabBar
                    }
                }
                .opacity(activeTab == .trending ? 1 : 0)
                .allowsHitTesting(activeTab == .trending)
                .accessibilityHidden(activeTab != .trending)
            }

            if visitedTabs.contains(.favorites) {
                NavigationStack {
                    FavoritesView(
                        catalog: catalog,
                        engagement: engagement,
                        onOpenSideMenu: { showingSideMenu = true },
                        onOpenSearch: { q in activeSearchRoute = SearchRoute(initialQuery: q) }
                    )
                    .safeAreaInset(edge: .bottom, spacing: 0) {
                        bottomTabBar
                    }
                }
                .opacity(activeTab == .favorites ? 1 : 0)
                .allowsHitTesting(activeTab == .favorites)
                .accessibilityHidden(activeTab != .favorites)
            }

            if visitedTabs.contains(.profile) {
                NavigationStack {
                    ProfileView(
                        catalog: catalog,
                        engagement: engagement
                    )
                    .safeAreaInset(edge: .bottom, spacing: 0) {
                        bottomTabBar
                    }
                }
                .opacity(activeTab == .profile ? 1 : 0)
                .allowsHitTesting(activeTab == .profile)
                .accessibilityHidden(activeTab != .profile)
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
                initialQuery: route.initialQuery
            )
        }
        .onAppear {
            catalog.hydratePersistedProjects(from: engagement)
        }
    }

    // MARK: - Exact 5-Item Xiaohongshu Bottom Bar (`f_008.png` & `f_013.png`)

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
            guard activeTab != tab else { return }
            GBHaptics.selection()
            visitedTabs.insert(tab)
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

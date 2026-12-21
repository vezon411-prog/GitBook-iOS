import SwiftUI

/// Screen 1: 首页 (`关注 / 发现 / 最新` + `推荐 AI 效率 苹果 设计 影音 硬件 开发 +` + 双列小红书瀑布流)
struct HomeFeedView: View {
    @ObservedObject var catalog: CatalogCoordinator
    @ObservedObject var engagement: UserEngagementStore
    let onOpenSideMenu: () -> Void
    let onOpenSearch: (String?) -> Void

    @State private var selectedTopTab: HomeTopFeedTab = .discover
    @State private var selectedChannel: DiscoveryChannel = .recommended
    @State private var showingChannelEditor = false
    @State private var selectedProject: RepoProject?

    var body: some View {
        let projects = catalog.projectsForHome(
            topTab: selectedTopTab,
            channel: selectedChannel,
            engagement: engagement
        )

        VStack(spacing: 0) {
            topNavigationBar
            if selectedTopTab == .discover {
                channelSelectorStrip
            }
            Divider().overlay(GBTheme.hairline)

            ScrollView {
                if let lang = catalog.selectedLanguageFilter, lang != "全部" {
                    activeLanguageFilterChip(lang)
                }

                if projects.isEmpty {
                    emptyFeedPlaceholder
                } else {
                    WaterfallMasonryGrid(
                        projects: projects,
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
            .refreshable {
                await catalog.refreshLiveChannel(selectedChannel)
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
        .sheet(isPresented: $showingChannelEditor) {
            ChannelEditorSheet(engagement: engagement, selectedChannel: $selectedChannel)
                .presentationDetents([.medium])
        }
    }

    // MARK: - Xiaohongshu Top Navigation (`≡` | `关注  发现  最新` | `🔍`)

    private var topNavigationBar: some View {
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
            .accessibilityIdentifier("home_side_menu_btn")

            Spacer()

            HStack(spacing: 24) {
                ForEach(HomeTopFeedTab.allCases) { tab in
                    let isSelected = (tab == selectedTopTab)
                    Button {
                        guard selectedTopTab != tab else { return }
                        GBHaptics.selection()
                        withAnimation(.spring(response: 0.25, dampingFraction: 0.82)) {
                            selectedTopTab = tab
                        }
                    } label: {
                        VStack(spacing: 5) {
                            Text(tab.rawValue)
                                .font(.system(size: 16.5, weight: isSelected ? .bold : .regular))
                                .foregroundStyle(isSelected ? GBTheme.primaryText : GBTheme.secondaryText)
                            Capsule()
                                .fill(isSelected ? GBTheme.brandRed : Color.clear)
                                .frame(width: 22, height: 2.8)
                        }
                        .padding(.top, 6)
                        .frame(minHeight: 44)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("home_top_tab_\(tab.rawValue)")
                }
            }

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
            .accessibilityLabel("搜索开源项目")
            .accessibilityIdentifier("home_search_btn")
        }
        .padding(.horizontal, 8)
        .background(GBTheme.cardSurface)
    }

    // MARK: - Sub-Channel Bar (`推荐  AI  效率  苹果  设计  影音  硬件  开发  +`)

    private var channelSelectorStrip: some View {
        HStack(spacing: 0) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 18) {
                    ForEach(engagement.activeChannels) { channel in
                        let active = (channel == selectedChannel)
                        Button {
                            guard selectedChannel != channel else { return }
                            GBHaptics.selection()
                            withAnimation(.easeInOut(duration: 0.18)) {
                                selectedChannel = channel
                            }
                        } label: {
                            Text(channel.rawValue)
                                .font(.system(size: 14.5, weight: active ? .bold : .regular))
                                .foregroundStyle(active ? GBTheme.primaryText : GBTheme.secondaryText)
                                .frame(minHeight: 36)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("channel_chip_\(channel.rawValue)")
                    }
                }
                .padding(.leading, 16)
                .padding(.trailing, 8)
            }

            Button {
                GBHaptics.selection()
                showingChannelEditor = true
            } label: {
                Image(systemName: "plus")
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(GBTheme.primaryText)
                    .frame(width: 40, height: 36)
                    .background(GBTheme.cardSurface)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("编辑频道分类")
            .accessibilityIdentifier("channel_edit_plus_btn")
        }
        .background(GBTheme.cardSurface)
    }

    private func activeLanguageFilterChip(_ lang: String) -> some View {
        HStack {
            Text("当前语言筛选：\(lang)")
                .font(.system(size: 12.5, weight: .medium))
                .foregroundStyle(GBTheme.secondaryText)
            Spacer()
            Button("清除") {
                catalog.selectedLanguageFilter = nil
            }
            .font(.system(size: 12.5, weight: .semibold))
            .foregroundStyle(GBTheme.brandRed)
        }
        .padding(.horizontal, 14)
        .padding(.top, 10)
    }

    private var emptyFeedPlaceholder: some View {
        VStack(spacing: 12) {
            Image(systemName: selectedTopTab == .following ? "person.2.wave.2" : "sparkles.rectangle.stack")
                .font(.system(size: 36))
                .foregroundStyle(GBTheme.tertiaryText)
            Text(selectedTopTab == .following ? "还没有关注任何开源作者" : "当前筛选下暂无项目")
                .font(.system(size: 15.5, weight: .semibold))
                .foregroundStyle(GBTheme.primaryText)
            Text(selectedTopTab == .following ? "在项目详情页右上角点「关注作者」，他们的作品会出现在这里" : "下拉可从 GitHub 实时拉取更多开源仓库")
                .font(.system(size: 13))
                .foregroundStyle(GBTheme.secondaryText)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 36)

            if selectedTopTab == .following {
                Button {
                    selectedTopTab = .discover
                } label: {
                    Text("去发现好项目")
                        .font(.system(size: 13.5, weight: .semibold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 18)
                        .padding(.vertical, 9)
                        .background(Capsule().fill(GBTheme.brandRed))
                }
                .buttonStyle(.plain)
                .padding(.top, 4)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 72)
    }
}

/// `+` Channel Customization Sheet
struct ChannelEditorSheet: View {
    @ObservedObject var engagement: UserEngagementStore
    @Binding var selectedChannel: DiscoveryChannel
    @Environment(\.dismiss) private var dismiss

    private let columns = Array(repeating: GridItem(.flexible(), spacing: 10), count: 4)

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 18) {
                Text("点击频道可添加或移除首页快捷分类（「推荐」常驻保留）")
                    .font(.system(size: 13))
                    .foregroundStyle(GBTheme.secondaryText)

                LazyVGrid(columns: columns, spacing: 10) {
                    ForEach(DiscoveryChannel.allCases) { channel in
                        let enabled = engagement.activeChannels.contains(channel)
                        Button {
                            GBHaptics.selection()
                            engagement.toggleChannel(channel)
                            if !engagement.activeChannels.contains(selectedChannel) {
                                selectedChannel = .recommended
                            }
                        } label: {
                            HStack(spacing: 3) {
                                Text(channel.rawValue)
                                    .font(.system(size: 13.5, weight: enabled ? .semibold : .regular))
                                if channel != .recommended {
                                    Image(systemName: enabled ? "checkmark" : "plus")
                                        .font(.system(size: 9.5, weight: .bold))
                                }
                            }
                            .foregroundStyle(enabled ? GBTheme.brandRed : GBTheme.primaryText)
                            .frame(maxWidth: .infinity)
                            .frame(height: 38)
                            .background(
                                RoundedRectangle(cornerRadius: 9, style: .continuous)
                                    .fill(enabled ? GBTheme.brandRed.opacity(0.11) : GBTheme.pillTrack)
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }
                Spacer()
            }
            .padding(18)
            .navigationTitle("频道管理")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("完成") { dismiss() }
                        .foregroundStyle(GBTheme.brandRed)
                }
            }
        }
    }
}

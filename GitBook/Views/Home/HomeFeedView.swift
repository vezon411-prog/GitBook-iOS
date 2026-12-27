import SwiftUI

/// Screen 1: 首页 (`关注 / 发现 / 最新` + 频道条 + 真实 GitHub 实时无限瀑布流 + 下拉换一批)
struct HomeFeedView: View {
    @ObservedObject var catalog: CatalogCoordinator
    @ObservedObject var engagement: UserEngagementStore
    let translator: TranslationCenter
    @Binding var selectedTopTab: HomeTopFeedTab
    @Binding var selectedChannel: DiscoveryChannel
    var reselectTrigger: Int = 0
    let onOpenSideMenu: () -> Void
    let onOpenSearch: (String?) -> Void

    @State private var showingChannelEditor = false
    @State private var selectedProject: RepoProject?

    private var activeFeedKey: String {
        catalog.homeFeedKey(
            topTab: selectedTopTab,
            channel: selectedChannel,
            followedOwners: engagement.followedOwners
        )
    }

    var body: some View {
        let feedKey = activeFeedKey
        let state = catalog.feedState(for: feedKey)
        let projects = catalog.projectsForHome(
            topTab: selectedTopTab,
            channel: selectedChannel,
            engagement: engagement
        )

        VStack(spacing: 0) {
            topNavigationBar
            if selectedTopTab == .discover {
                channelSelectorStrip
            } else if selectedTopTab == .following && !engagement.followedOwners.isEmpty {
                followedOwnersStrip
            }
            Divider().overlay(GBTheme.hairline)

            ScrollViewReader { scrollProxy in
                ScrollView {
                    Color.clear.frame(height: 0).id("home_feed_top_anchor")

                    if state.isRefreshing {
                        HStack(spacing: 7) {
                            ProgressView().scaleEffect(0.75)
                            Text("正在为你换一批新鲜开源项目...")
                                .font(.system(size: 12, weight: .medium))
                                .foregroundStyle(GBTheme.secondaryText)
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(Capsule().fill(GBTheme.cardSurface))
                        .overlay(Capsule().stroke(GBTheme.hairline, lineWidth: 0.7))
                        .padding(.top, 8)
                        .accessibilityIdentifier("home_refreshing_indicator")
                    }

                    if let lang = catalog.selectedLanguageFilter, lang != "全部" {
                        activeLanguageFilterChip(lang)
                    }

                    if let err = state.errorMessage {
                        FeedNoticeBannerView(
                            message: projects.isEmpty ? err : "\(err)（当前展示缓存内容）",
                            isError: true,
                            retryTitle: "重试"
                        ) {
                            Task {
                                await catalog.refreshHome(
                                    topTab: selectedTopTab,
                                    channel: selectedChannel,
                                    engagement: engagement
                                )
                            }
                        }
                    } else if let notice = state.statusNotice, !state.isRefreshing {
                        FeedNoticeBannerView(message: notice, isError: false)
                    }

                    if projects.isEmpty && (state.isLoading || !state.hasLoadedLive) && !(selectedTopTab == .following && engagement.followedOwners.isEmpty) {
                        WaterfallSkeletonGrid()
                    } else if projects.isEmpty {
                        emptyFeedPlaceholder
                    } else {
                        WaterfallMasonryGrid(
                            projects: projects,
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
                                Task {
                                    await catalog.loadMoreHome(
                                        topTab: selectedTopTab,
                                        channel: selectedChannel,
                                        engagement: engagement
                                    )
                                }
                            }
                        )
                    }
                }
                .background(GBTheme.canvasBackground)
                .refreshable {
                    GBHaptics.impact(.light)
                    await Task { @MainActor in
                        await catalog.refreshHome(
                            topTab: selectedTopTab,
                            channel: selectedChannel,
                            engagement: engagement
                        )
                    }.value
                }
                .onChange(of: reselectTrigger) { _ in
                    withAnimation(.easeOut(duration: 0.25)) {
                        scrollProxy.scrollTo("home_feed_top_anchor", anchor: .top)
                    }
                    Task {
                        await catalog.refreshHome(
                            topTab: selectedTopTab,
                            channel: selectedChannel,
                            engagement: engagement
                        )
                    }
                }
            }
        }
        .background(GBTheme.cardSurface)
        .toolbar(.hidden, for: .navigationBar)
        .task(id: feedKey) {
            await catalog.loadHomeIfNeeded(
                topTab: selectedTopTab,
                channel: selectedChannel,
                engagement: engagement
            )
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
        .sheet(isPresented: $showingChannelEditor) {
            ChannelEditorSheet(engagement: engagement, selectedChannel: $selectedChannel)
                .presentationDetents([.medium])
        }
    }

    // MARK: - Xiaohongshu Top Navigation (`≡` | `关注  发现  最新` | `译中` `🔍`)

    private var topNavigationBar: some View {
        ZStack {
            HStack(spacing: 22) {
                ForEach(HomeTopFeedTab.allCases) { tab in
                    let isSelected = (tab == selectedTopTab)
                    Button {
                        if selectedTopTab == tab {
                            GBHaptics.impact(.light)
                            Task {
                                await catalog.refreshHome(
                                    topTab: selectedTopTab,
                                    channel: selectedChannel,
                                    engagement: engagement
                                )
                            }
                        } else {
                            GBHaptics.selection()
                            withAnimation(.spring(response: 0.25, dampingFraction: 0.82)) {
                                selectedTopTab = tab
                            }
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
                .accessibilityLabel("搜索开源项目")
                .accessibilityIdentifier("home_search_btn")
            }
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
                            if selectedChannel == channel {
                                // Re-tapping active channel acts as one-tap "换一批"
                                GBHaptics.impact(.light)
                                Task {
                                    await catalog.refreshHome(
                                        topTab: .discover,
                                        channel: channel,
                                        engagement: engagement
                                    )
                                }
                            } else {
                                GBHaptics.selection()
                                withAnimation(.easeInOut(duration: 0.18)) {
                                    selectedChannel = channel
                                }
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

    private var followedOwnersStrip: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(Array(engagement.followedOwners).sorted(), id: \.self) { owner in
                    HStack(spacing: 5) {
                        OwnerMiniAvatarView(
                            owner: owner,
                            avatarURL: "https://avatars.githubusercontent.com/\(owner)?s=64",
                            size: 18
                        )
                        Text("@\(owner)")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(GBTheme.primaryText)
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(Capsule().fill(GBTheme.pillTrack))
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 7)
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
                GBHaptics.selection()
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
            Text(selectedTopTab == .following ? "在项目详情页右上角点「关注作者」，他们最新的 GitHub 作品会实时同步到这里" : "下拉或点击下方按钮，从 GitHub 重新拉取实时项目")
                .font(.system(size: 13))
                .foregroundStyle(GBTheme.secondaryText)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 36)

            Button {
                GBHaptics.selection()
                if selectedTopTab == .following && engagement.followedOwners.isEmpty {
                    selectedTopTab = .discover
                } else {
                    Task {
                        await catalog.refreshHome(
                            topTab: selectedTopTab,
                            channel: selectedChannel,
                            engagement: engagement
                        )
                    }
                }
            } label: {
                Text(selectedTopTab == .following && engagement.followedOwners.isEmpty ? "去发现好项目" : "重新拉取实时数据")
                    .font(.system(size: 13.5, weight: .semibold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 18)
                    .padding(.vertical, 9)
                    .background(Capsule().fill(GBTheme.brandRed))
            }
            .buttonStyle(.plain)
            .padding(.top, 4)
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

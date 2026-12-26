import SwiftUI

/// Screen 3: 收藏夹 (`收藏 / 喜欢 / GitHub Star` 独立分开看 + 桶内筛选 + 免密或 PAT 同步 GitHub Stars)
struct FavoritesView: View {
    @ObservedObject var catalog: CatalogCoordinator
    @ObservedObject var engagement: UserEngagementStore
    @ObservedObject var translator: TranslationCenter
    @Binding var selectedBucket: CollectionBucket
    let onOpenSideMenu: () -> Void
    let onOpenSearch: (String?) -> Void

    @State private var selectedProject: RepoProject?
    @State private var showingStarSyncSheet = false
    @State private var filterText: String = ""

    private func filtered(_ items: [RepoProject]) -> [RepoProject] {
        let q = filterText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !q.isEmpty else { return items }
        return items.filter { proj in
            proj.name.lowercased().contains(q)
                || proj.owner.lowercased().contains(q)
                || proj.language.lowercased().contains(q)
                || proj.chineseHeadline.lowercased().contains(q)
                || translator.displayHeadline(for: proj).lowercased().contains(q)
        }
    }

    var body: some View {
        let rawItems = catalog.projectsForCollection(bucket: selectedBucket, engagement: engagement)
        let items = filtered(rawItems)

        VStack(spacing: 0) {
            topHeaderBar

            SegmentedPillBar(
                items: CollectionBucket.allCases,
                selection: $selectedBucket,
                titleProvider: { $0.rawValue }
            )
            .padding(.horizontal, 12)
            .padding(.top, 4)
            .padding(.bottom, 10)
            .background(GBTheme.cardSurface)

            Divider().overlay(GBTheme.hairline)

            ScrollView {
                if selectedBucket == .githubStar {
                    githubStarSyncBanner
                }

                if rawItems.count > 2 || !filterText.isEmpty {
                    HStack(spacing: 8) {
                        Image(systemName: "line.3.horizontal.decrease.circle")
                            .font(.system(size: 14))
                            .foregroundStyle(GBTheme.secondaryText)
                        TextField("在「\(selectedBucket.rawValue)」中筛选项目...", text: $filterText)
                            .font(.system(size: 13.5))
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                        if !filterText.isEmpty {
                            Button {
                                filterText = ""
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
                    .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(GBTheme.cardSurface))
                    .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).stroke(GBTheme.hairline, lineWidth: 0.7))
                    .padding(.horizontal, 10)
                    .padding(.top, 8)
                }

                if items.isEmpty {
                    emptyCollectionView(isFilteredEmpty: !rawItems.isEmpty)
                } else {
                    WaterfallMasonryGrid(
                        projects: items,
                        translator: translator,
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
        .background(GBTheme.cardSurface)
        .toolbar(.hidden, for: .navigationBar)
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
        .sheet(isPresented: $showingStarSyncSheet) {
            GitHubStarSyncSheet(catalog: catalog, engagement: engagement)
                .presentationDetents([.medium])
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

            Text("收藏夹")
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
            .accessibilityLabel("搜索收藏项目")
        }
        .padding(.horizontal, 8)
        .background(GBTheme.cardSurface)
    }

    private var githubStarSyncBanner: some View {
        let hasToken = KeychainTokenStore.readToken() != nil
        let statusLine: String = {
            if !engagement.githubUsername.isEmpty {
                return "已关联 @\(engagement.githubUsername) 的 GitHub Star"
            }
            if hasToken {
                return "已配置访问令牌，可直接同步当前账号全部 Star"
            }
            return "输入 GitHub 用户名即可免密同步公开 Star 列表"
        }()

        return HStack(spacing: 10) {
            Image(systemName: "star.circle.fill")
                .font(.system(size: 18))
                .foregroundStyle(GBTheme.brandRed)
            Text(statusLine)
                .font(.system(size: 12.5))
                .foregroundStyle(GBTheme.secondaryText)
                .lineLimit(1)
            Spacer()
            Button {
                showingStarSyncSheet = true
            } label: {
                Text(engagement.githubUsername.isEmpty && !hasToken ? "同步" : "刷新")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(GBTheme.brandRed)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(Capsule().fill(GBTheme.brandRed.opacity(0.12)))
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
        .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(GBTheme.cardSurface))
        .padding(.horizontal, 10)
        .padding(.top, 8)
    }

    private func emptyCollectionView(isFilteredEmpty: Bool) -> some View {
        VStack(spacing: 12) {
            Image(systemName: isFilteredEmpty ? "magnifyingglass" : (selectedBucket == .bookmarked ? "bookmark" : (selectedBucket == .liked ? "heart" : "star")))
                .font(.system(size: 36))
                .foregroundStyle(GBTheme.tertiaryText)
            Text(isFilteredEmpty ? "没有匹配「\(filterText)」的项目" : "「\(selectedBucket.rawValue)」里还没有项目")
                .font(.system(size: 15.5, weight: .semibold))
                .foregroundStyle(GBTheme.primaryText)
            Text(isFilteredEmpty ? "尝试清空关键词查看全部项目" : emptyHintText)
                .font(.system(size: 13))
                .foregroundStyle(GBTheme.secondaryText)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 36)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 76)
    }

    private var emptyHintText: String {
        switch selectedBucket {
        case .bookmarked:
            return "在项目详情页点亮底部的书签图标，把值得慢慢读源码的好项目收进本机收藏"
        case .liked:
            return "在瀑布流卡片右下角或详情页点亮红心，标记你喜欢的灵感项目"
        case .githubStar:
            return "在项目详情页点击「GitHub Star」或从上方同步你的 GitHub 账号 Star 清单"
        }
    }
}

struct GitHubStarSyncSheet: View {
    @ObservedObject var catalog: CatalogCoordinator
    @ObservedObject var engagement: UserEngagementStore
    @Environment(\.dismiss) private var dismiss

    @State private var usernameInput: String = ""
    @State private var isSyncing = false
    @State private var statusMessage: String?

    private var hasToken: Bool {
        KeychainTokenStore.readToken() != nil
    }

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 16) {
                Text(hasToken
                     ? "已检测到系统钥匙串中的 GitHub 令牌：留空可直接同步当前授权账号的全部 Star，或输入任意公开用户名拉取其 Star 清单。"
                     : "无需密码，直接输入任意 GitHub 用户名即可拉取公开的 Star 仓库列表（与本机收藏、喜欢完全独立存放）。")
                    .font(.system(size: 13.5))
                    .foregroundStyle(GBTheme.secondaryText)

                TextField(hasToken ? "留空同步已授权账号，或输入用户名" : "GitHub 用户名（例如 sindresorhus）", text: $usernameInput)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .padding(12)
                    .background(RoundedRectangle(cornerRadius: 10).fill(GBTheme.pillTrack))

                if let msg = statusMessage {
                    Text(msg)
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(GBTheme.brandRed)
                }

                Button {
                    Task { await performSync() }
                } label: {
                    HStack {
                        if isSyncing {
                            ProgressView().tint(.white)
                        }
                        Text(isSyncing ? "正在从 GitHub 同步..." : "立即同步 GitHub Stars")
                            .font(.system(size: 15, weight: .semibold))
                    }
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .frame(height: 46)
                    .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(GBTheme.brandRed))
                }
                .buttonStyle(.plain)
                .disabled(isSyncing || (!hasToken && usernameInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty))

                Spacer()
            }
            .padding(18)
            .navigationTitle("同步 GitHub Star")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("关闭") { dismiss() }
                }
            }
            .onAppear {
                usernameInput = engagement.githubUsername
            }
        }
    }

    private func performSync() async {
        isSyncing = true
        statusMessage = nil
        do {
            let count = try await catalog.syncGitHubStars(username: usernameInput, engagement: engagement)
            GBHaptics.success()
            statusMessage = "已成功同步 \(count) 个 GitHub Star 项目！"
            try? await Task.sleep(nanoseconds: 700_000_000)
            dismiss()
        } catch {
            statusMessage = error.localizedDescription
        }
        isSyncing = false
    }
}

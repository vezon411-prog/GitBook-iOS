import SwiftUI

/// Screen 4: 项目详情页 ("先看效果图再读代码" — 1:1 exact match to f_016.png)
struct ProjectDetailView: View {
    let projectID: String
    let fallbackProject: RepoProject
    @ObservedObject var catalog: CatalogCoordinator
    @ObservedObject var engagement: UserEngagementStore
    var onTapHashtag: ((String) -> Void)?

    @Environment(\.dismiss) private var dismiss
    @State private var currentSlideIndex: Int = 0
    @State private var showingLightbox = false
    @State private var showingCommentComposer = false
    @State private var draftCommentText: String = ""
    @State private var workspaceRoute: WorkspaceRoute?

    private struct WorkspaceRoute: Identifiable, Hashable {
        let id = UUID()
        let tab: RepoWorkspaceTab
    }

    private var project: RepoProject {
        catalog.project(for: projectID) ?? fallbackProject
    }

    var body: some View {
        let isFollowed = engagement.isFollowingOwner(project.owner)
        let isLiked = engagement.isLiked(project.id)
        let isBookmarked = engagement.isBookmarked(project.id)
        let isStarred = engagement.isGitHubStarred(project.id)
        let comments = engagement.mergedComments(for: project)

        VStack(spacing: 0) {
            detailTopBar(isFollowed: isFollowed)
            Divider().overlay(GBTheme.hairline)

            ScrollViewReader { proxy in
                ScrollView {
                    VStack(alignment: .leading, spacing: 0) {
                        heroScreenshotSection

                        VStack(alignment: .leading, spacing: 14) {
                            // Bold Chinese Editorial Headline
                            Text(project.chineseHeadline)
                                .font(.system(size: 19, weight: .bold))
                                .foregroundStyle(GBTheme.primaryText)
                                .lineSpacing(3)

                            // Curated Chinese Editorial Body
                            Text(project.chineseEditorial)
                                .font(.system(size: 15.5, weight: .regular))
                                .foregroundStyle(GBTheme.primaryText.opacity(0.9))
                                .lineSpacing(5)

                            // Wrapping Blue Hashtags (`#AI #苹果 #设计 ...`)
                            HashtagWrappingView(tags: project.hashtags) { tappedTag in
                                onTapHashtag?(tappedTag)
                            }

                            // Technical Metadata Strip (`</> Swift · GPL-3.0 · ⑂ 363`)
                            technicalMetadataStrip

                            // GitHub Star Action Card (`GitHub Star   ☆ 8.0k`)
                            githubStarCard(isStarred: isStarred)
                                .padding(.top, 2)

                            // Two Direct Action Rows (`</> 浏览源码与动态 >` & `📖 阅读 README >`)
                            VStack(spacing: 0) {
                                Button {
                                    GBHaptics.selection()
                                    workspaceRoute = WorkspaceRoute(tab: .source)
                                } label: {
                                    HStack(spacing: 11) {
                                        Image(systemName: "chevron.left.forwardslash.chevron.right")
                                            .font(.system(size: 14, weight: .semibold))
                                            .foregroundStyle(GBTheme.primaryText)
                                            .frame(width: 22)
                                        Text("浏览源码与动态")
                                            .font(.system(size: 15.5, weight: .semibold))
                                            .foregroundStyle(GBTheme.primaryText)
                                        Spacer()
                                        Image(systemName: "chevron.right")
                                            .font(.system(size: 13, weight: .medium))
                                            .foregroundStyle(GBTheme.tertiaryText)
                                    }
                                    .frame(height: 50)
                                    .contentShape(Rectangle())
                                }
                                .buttonStyle(.plain)
                                .accessibilityIdentifier("detail_open_source_row")

                                Divider().overlay(GBTheme.hairline)

                                Button {
                                    GBHaptics.selection()
                                    workspaceRoute = WorkspaceRoute(tab: .readme)
                                } label: {
                                    HStack(spacing: 11) {
                                        Image(systemName: "book")
                                            .font(.system(size: 15, weight: .semibold))
                                            .foregroundStyle(GBTheme.primaryText)
                                            .frame(width: 22)
                                        Text("阅读 README")
                                            .font(.system(size: 15.5, weight: .semibold))
                                            .foregroundStyle(GBTheme.primaryText)
                                        Spacer()
                                        Image(systemName: "chevron.right")
                                            .font(.system(size: 13, weight: .medium))
                                            .foregroundStyle(GBTheme.tertiaryText)
                                    }
                                    .frame(height: 50)
                                    .contentShape(Rectangle())
                                }
                                .buttonStyle(.plain)
                                .accessibilityIdentifier("detail_open_readme_row")
                            }
                            .padding(.top, 2)

                            Divider().overlay(GBTheme.hairline)
                                .padding(.vertical, 6)

                            // Discussion Section
                            commentsSection(comments: comments)
                                .id("comments_anchor")
                        }
                        .padding(.horizontal, 16)
                        .padding(.top, 16)
                        .padding(.bottom, 28)
                    }
                }
                .background(GBTheme.cardSurface)
                .safeAreaInset(edge: .bottom) {
                    bottomEngagementDock(
                        isLiked: isLiked,
                        isBookmarked: isBookmarked,
                        commentCount: comments.count,
                        onScrollToComments: {
                            withAnimation {
                                proxy.scrollTo("comments_anchor", anchor: .top)
                            }
                        }
                    )
                }
            }
        }
        .background(GBTheme.cardSurface)
        .toolbar(.hidden, for: .navigationBar)
        .gbNavigationDestination(item: $workspaceRoute) { route in
            RepoWorkspaceView(
                project: project,
                initialTab: route.tab
            )
        }
        .fullScreenCover(isPresented: $showingLightbox) {
            ScreenshotLightboxView(project: project, slideIndex: currentSlideIndex)
        }
        .sheet(isPresented: $showingCommentComposer) {
            commentComposerSheet
                .presentationDetents([.height(230)])
        }
    }

    // MARK: - Detail Top Bar (`< [Avatar] MochiDiffusion` ... `关注作者` + Share)

    private func detailTopBar(isFollowed: Bool) -> some View {
        HStack(spacing: 10) {
            Button {
                dismiss()
            } label: {
                Image(systemName: "chevron.left")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(GBTheme.primaryText)
                    .frame(width: 36, height: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("返回")
            .accessibilityIdentifier("detail_back_btn")

            OwnerMiniAvatarView(owner: project.owner, avatarURL: project.ownerAvatarURL, size: 28)

            Text(project.name)
                .font(.system(size: 15.5, weight: .bold))
                .foregroundStyle(GBTheme.primaryText)
                .lineLimit(1)

            Spacer(minLength: 6)

            Button {
                GBHaptics.impact(.light)
                engagement.toggleFollowOwner(project.owner)
            } label: {
                Text(isFollowed ? "已关注" : "关注作者")
                    .font(.system(size: 12.5, weight: .semibold))
                    .foregroundStyle(isFollowed ? GBTheme.secondaryText : GBTheme.brandRed)
                    .padding(.horizontal, 13)
                    .frame(height: 30)
                    .background(
                        Capsule()
                            .stroke(isFollowed ? GBTheme.hairline : GBTheme.brandRed, lineWidth: 1.2)
                    )
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("detail_follow_author_btn")

            if let shareURL = URL(string: project.githubWebURL) {
                ShareLink(
                    item: shareURL,
                    subject: Text(project.fullName),
                    message: Text("\(project.chineseHeadline) — \(project.githubWebURL)")
                ) {
                    Image(systemName: "square.and.arrow.up")
                        .font(.system(size: 17, weight: .medium))
                        .foregroundStyle(GBTheme.primaryText)
                        .frame(width: 38, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("分享项目")
            }
        }
        .padding(.horizontal, 8)
        .background(GBTheme.cardSurface)
    }

    // MARK: - Hero Screenshot Showcase + Zoom Expand Button

    private var heroScreenshotSection: some View {
        let slideCount = max(1, project.screenshots.count)
        return ZStack(alignment: .bottomTrailing) {
            TabView(selection: $currentSlideIndex) {
                ForEach(0..<slideCount, id: \.self) { idx in
                    Button {
                        GBHaptics.selection()
                        showingLightbox = true
                    } label: {
                        ProjectHeroShowcaseCanvas(project: project, slideIndex: idx)
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                    }
                    .buttonStyle(.plain)
                    .tag(idx)
                }
            }
            .tabViewStyle(.page(indexDisplayMode: slideCount > 1 ? .automatic : .never))
            .frame(height: 245)

            Button {
                GBHaptics.selection()
                showingLightbox = true
            } label: {
                Image(systemName: "arrow.up.left.and.arrow.down.right")
                    .font(.system(size: 12.5, weight: .bold))
                    .foregroundStyle(.white)
                    .frame(width: 30, height: 30)
                    .background(Circle().fill(Color.black.opacity(0.55)))
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
                    .padding(7)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("全屏放大项目截图")
            .accessibilityHint("打开支持双指捏合缩放的全屏大图预览")
            .accessibilityIdentifier("detail_zoom_screenshot_btn")
        }
    }

    private var technicalMetadataStrip: some View {
        HStack(spacing: 14) {
            HStack(spacing: 4) {
                Image(systemName: "chevron.left.forwardslash.chevron.right")
                    .font(.system(size: 11, weight: .medium))
                Text(project.language)
            }
            HStack(spacing: 4) {
                Image(systemName: "point.3.connected.trianglepath.dotted")
                    .font(.system(size: 11, weight: .medium))
                Text(project.license)
            }
            HStack(spacing: 4) {
                Image(systemName: "tuningfork")
                    .font(.system(size: 11, weight: .medium))
                Text("\(project.forks)")
            }
        }
        .font(.system(size: 12.5, weight: .regular))
        .foregroundStyle(GBTheme.secondaryText)
    }

    private func githubStarCard(isStarred: Bool) -> some View {
        Button {
            GBHaptics.impact(.medium)
            let nowStarred = engagement.toggleGitHubStar(for: project.id, snapshot: project)
            catalog.adjustLocalStarCount(for: project.id, delta: nowStarred ? 1 : -1)
            Task {
                _ = await GitHubAPIService.shared.pushAuthenticatedStarState(
                    owner: project.owner,
                    repo: project.name,
                    shouldStar: nowStarred
                )
            }
        } label: {
            HStack {
                Text("GitHub Star")
                    .font(.system(size: 15.5, weight: .semibold))
                    .foregroundStyle(GBTheme.primaryText)
                Spacer()
                HStack(spacing: 6) {
                    Image(systemName: isStarred ? "star.fill" : "star")
                        .font(.system(size: 17, weight: .medium))
                        .foregroundStyle(isStarred ? Color.orange : GBTheme.secondaryText)
                    Text(project.formattedStars)
                        .font(.system(size: 15.5, weight: .bold, design: .rounded))
                        .foregroundStyle(GBTheme.primaryText)
                }
            }
            .padding(.horizontal, 16)
            .frame(height: 52)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(GBTheme.pillTrack)
            )
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("detail_github_star_card")
    }

    private func commentsSection(comments: [DiscussionComment]) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("共 \(comments.count) 条讨论")
                .font(.system(size: 13.5, weight: .semibold))
                .foregroundStyle(GBTheme.secondaryText)

            if comments.isEmpty {
                Text("还没有讨论，点下方「参与讨论...」聊聊你的使用体验吧")
                    .font(.system(size: 13.5))
                    .foregroundStyle(GBTheme.tertiaryText)
                    .padding(.vertical, 8)
            } else {
                ForEach(comments) { item in
                    HStack(alignment: .top, spacing: 10) {
                        Image(systemName: item.avatarSymbol)
                            .font(.system(size: 16))
                            .foregroundStyle(GBTheme.brandRed)
                            .frame(width: 30, height: 30)
                            .background(Circle().fill(GBTheme.pillTrack))

                        VStack(alignment: .leading, spacing: 4) {
                            HStack {
                                Text(item.author)
                                    .font(.system(size: 12.5, weight: .semibold))
                                    .foregroundStyle(GBTheme.secondaryText)
                                Text("· \(item.dateText)")
                                    .font(.system(size: 11.5))
                                    .foregroundStyle(GBTheme.tertiaryText)
                            }
                            Text(item.content)
                                .font(.system(size: 14))
                                .foregroundStyle(GBTheme.primaryText)
                                .lineSpacing(2.5)
                        }
                        Spacer(minLength: 0)
                    }
                }
            }
        }
    }

    // MARK: - Sticky Bottom Xiaohongshu Engagement Bar (`✎ 参与讨论...` + ❤️ + 🔖 + 💬 + 📤)

    private func bottomEngagementDock(
        isLiked: Bool,
        isBookmarked: Bool,
        commentCount: Int,
        onScrollToComments: @escaping () -> Void
    ) -> some View {
        VStack(spacing: 0) {
            Divider().overlay(GBTheme.hairline)
            HStack(spacing: 14) {
                Button {
                    showingCommentComposer = true
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "pencil.line")
                            .font(.system(size: 13.5))
                        Text("参与讨论...")
                            .font(.system(size: 14))
                        Spacer()
                    }
                    .foregroundStyle(GBTheme.secondaryText)
                    .padding(.horizontal, 14)
                    .frame(height: 36)
                    .background(Capsule().fill(GBTheme.pillTrack))
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("detail_comment_input_btn")

                Button {
                    GBHaptics.impact(.light)
                    engagement.toggleLike(for: project.id, snapshot: project)
                } label: {
                    Image(systemName: isLiked ? "heart.fill" : "heart")
                        .font(.system(size: 20, weight: .medium))
                        .foregroundStyle(isLiked ? GBTheme.brandRed : GBTheme.primaryText)
                        .frame(width: 36, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(isLiked ? "取消喜欢" : "喜欢")
                .accessibilityIdentifier("detail_like_btn")

                Button {
                    GBHaptics.impact(.light)
                    engagement.toggleBookmark(for: project.id, snapshot: project)
                } label: {
                    Image(systemName: isBookmarked ? "bookmark.fill" : "bookmark")
                        .font(.system(size: 19, weight: .medium))
                        .foregroundStyle(isBookmarked ? GBTheme.brandRed : GBTheme.primaryText)
                        .frame(width: 36, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(isBookmarked ? "取消本机收藏" : "加入本机收藏")
                .accessibilityIdentifier("detail_bookmark_btn")

                Button {
                    GBHaptics.selection()
                    onScrollToComments()
                } label: {
                    Image(systemName: "bubble.right")
                        .font(.system(size: 19, weight: .medium))
                        .foregroundStyle(GBTheme.primaryText)
                        .frame(width: 36, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("查看 \(commentCount) 条讨论")

                if let shareURL = URL(string: project.githubWebURL) {
                    ShareLink(item: shareURL) {
                        Image(systemName: "square.and.arrow.up")
                            .font(.system(size: 19, weight: .medium))
                            .foregroundStyle(GBTheme.primaryText)
                            .frame(width: 36, height: 44)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("分享仓库链接")
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 6)
            .background(GBTheme.cardSurface)
        }
    }

    private var commentComposerSheet: some View {
        NavigationStack {
            VStack(spacing: 12) {
                TextEditor(text: $draftCommentText)
                    .font(.system(size: 15))
                    .padding(8)
                    .background(RoundedRectangle(cornerRadius: 10).fill(GBTheme.pillTrack))
                    .scrollContentBackground(.hidden)

                HStack {
                    Spacer()
                    Button {
                        engagement.addComment(to: project.id, text: draftCommentText)
                        draftCommentText = ""
                        GBHaptics.success()
                        showingCommentComposer = false
                    } label: {
                        Text("发送")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 20)
                            .padding(.vertical, 8)
                            .background(Capsule().fill(GBTheme.brandRed))
                    }
                    .buttonStyle(.plain)
                    .disabled(draftCommentText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
            .padding(16)
            .navigationTitle("参与讨论")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { showingCommentComposer = false }
                }
            }
        }
    }
}

/// Flow-wrapped Hashtags (`#AI #苹果 #设计 ...`) compatible back to iOS 16 via `Layout`.
struct HashtagWrappingView: View {
    let tags: [String]
    let onTapTag: (String) -> Void

    var body: some View {
        FlowWrapLayout(horizontalSpacing: 8, verticalSpacing: 6) {
            ForEach(tags, id: \.self) { tag in
                Button {
                    GBHaptics.selection()
                    onTapTag(tag)
                } label: {
                    Text("#\(tag)")
                        .font(.system(size: 14, weight: .regular))
                        .foregroundStyle(GBTheme.topicBlue)
                }
                .buttonStyle(.plain)
            }
        }
    }
}

struct FlowWrapLayout: Layout {
    var horizontalSpacing: CGFloat = 8
    var verticalSpacing: CGFloat = 6

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let maxWidth = proposal.width ?? 340
        var x: CGFloat = 0
        var y: CGFloat = 0
        var rowHeight: CGFloat = 0

        for sub in subviews {
            let size = sub.sizeThatFits(.unspecified)
            if x + size.width > maxWidth && x > 0 {
                x = 0
                y += rowHeight + verticalSpacing
                rowHeight = 0
            }
            x += size.width + horizontalSpacing
            rowHeight = max(rowHeight, size.height)
        }
        return CGSize(width: maxWidth, height: y + rowHeight)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX
        var y = bounds.minY
        var rowHeight: CGFloat = 0

        for sub in subviews {
            let size = sub.sizeThatFits(.unspecified)
            if x + size.width > bounds.maxX && x > bounds.minX {
                x = bounds.minX
                y += rowHeight + verticalSpacing
                rowHeight = 0
            }
            sub.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(size))
            x += size.width + horizontalSpacing
            rowHeight = max(rowHeight, size.height)
        }
    }
}

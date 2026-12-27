import SwiftUI

/// True 2-Column Height-Balanced Xiaohongshu Waterfall Masonry Grid with Proactive Endless Auto-Scroll & Live Translation.
struct WaterfallMasonryGrid: View {
    let projects: [RepoProject]
    let translator: TranslationCenter
    let isLikedProvider: (String) -> Bool
    let onToggleLike: (RepoProject) -> Void
    let onSelectProject: (RepoProject) -> Void
    var hasMore: Bool = false
    var isLoadingMore: Bool = false
    var loadMoreError: String? = nil
    var onLoadMore: (() -> Void)? = nil

    @State private var isBottomSentinelVisible: Bool = false

    private var splitColumns: (left: [(index: Int, project: RepoProject)], right: [(index: Int, project: RepoProject)]) {
        var left: [(Int, RepoProject)] = []
        var right: [(Int, RepoProject)] = []
        var leftHeight: Double = 0
        var rightHeight: Double = 0

        for (idx, proj) in projects.enumerated() {
            // Use immutable source length + coverHeightRatio so live Chinese translations never shift cards across columns!
            let textExtra = proj.chineseHeadline.count > 14 ? 0.34 : 0.24
            let est = proj.coverHeightRatio + textExtra
            if leftHeight <= rightHeight {
                left.append((idx, proj))
                leftHeight += est
            } else {
                right.append((idx, proj))
                rightHeight += est
            }
        }
        return (left, right)
    }

    private var prefetchThresholdIndex: Int {
        max(0, projects.count - 8)
    }

    private var sentinelTriggerKey: String {
        "\(projects.count)|\(isLoadingMore)|\(hasMore)|\(isBottomSentinelVisible)|\(loadMoreError ?? "")"
    }

    var body: some View {
        let cols = splitColumns
        let threshold = prefetchThresholdIndex

        VStack(spacing: 0) {
            HStack(alignment: .top, spacing: 9) {
                LazyVStack(spacing: 9) {
                    ForEach(cols.left, id: \.project.id) { entry in
                        cardRow(project: entry.project, index: entry.index, prefetchThreshold: threshold)
                    }
                }
                .frame(maxWidth: .infinity)

                LazyVStack(spacing: 9) {
                    ForEach(cols.right, id: \.project.id) { entry in
                        cardRow(project: entry.project, index: entry.index, prefetchThreshold: threshold)
                    }
                }
                .frame(maxWidth: .infinity)
            }
            .padding(.horizontal, 10)
            .padding(.top, 8)

            // Bottom continuous auto-load sentinel (re-triggers immediately if user is already at bottom when a batch completes!)
            if onLoadMore != nil {
                Color.clear
                    .frame(height: 1)
                    .onAppear {
                        isBottomSentinelVisible = true
                        triggerAutoLoadIfReady()
                    }
                    .onDisappear {
                        isBottomSentinelVisible = false
                    }
                    .task(id: sentinelTriggerKey) {
                        if isBottomSentinelVisible && hasMore && !isLoadingMore && loadMoreError == nil {
                            onLoadMore?()
                        }
                    }
            }

            paginationFooter
        }
        .padding(.bottom, 22)
        .onChange(of: projects.first?.id) { _ in
            // Immediately batch-translate the first visible screen of cards right after refresh/load
            translator.requestBatch(Array(projects.prefix(10)))
        }
        .onAppear {
            translator.requestBatch(Array(projects.prefix(10)))
        }
    }

    private func cardRow(project: RepoProject, index: Int, prefetchThreshold: Int) -> some View {
        ProjectWaterfallCardView(
            project: project,
            translator: translator,
            isLiked: isLikedProvider(project.id),
            onToggleLike: { onToggleLike(project) },
            onTapCard: { onSelectProject(project) }
        )
        .onAppear {
            // Translate this card + eagerly pre-translate the next 4 upcoming cards so scrolling shows Chinese immediately
            translator.request(project)
            let lookaheadEnd = min(projects.count, index + 5)
            if index + 1 < lookaheadEnd {
                translator.requestBatch(Array(projects[(index + 1)..<lookaheadEnd]))
            }
            // Proactive Xiaohongshu infinite prefetch: start fetching next 40 repos ~8 cards before the bottom
            if index >= prefetchThreshold && hasMore && !isLoadingMore && loadMoreError == nil {
                onLoadMore?()
            }
        }
    }

    private func triggerAutoLoadIfReady() {
        guard hasMore && !isLoadingMore && loadMoreError == nil else { return }
        onLoadMore?()
    }

    @ViewBuilder
    private var paginationFooter: some View {
        if onLoadMore != nil {
            if isLoadingMore {
                HStack(spacing: 8) {
                    ProgressView().scaleEffect(0.85)
                    Text("正在自动发现更多新项目...")
                        .font(.system(size: 12.5))
                        .foregroundStyle(GBTheme.secondaryText)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 18)
                .accessibilityIdentifier("feed_loading_more_footer")
            } else if let err = loadMoreError, hasMore {
                VStack(spacing: 8) {
                    Text(err)
                        .font(.system(size: 12))
                        .foregroundStyle(GBTheme.secondaryText)
                        .multilineTextAlignment(.center)
                    Button {
                        GBHaptics.selection()
                        onLoadMore?()
                    } label: {
                        Text("点击继续加载新内容")
                            .font(.system(size: 12.5, weight: .semibold))
                            .foregroundStyle(GBTheme.brandRed)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 6)
                            .background(Capsule().fill(GBTheme.brandRed.opacity(0.11)))
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, 18)
                .padding(.vertical, 16)
            } else if hasMore {
                HStack(spacing: 6) {
                    Image(systemName: "arrow.down.circle")
                        .font(.system(size: 12))
                    Text("继续下滑，自动加载更多新鲜开源项目")
                        .font(.system(size: 12))
                }
                .foregroundStyle(GBTheme.tertiaryText)
                .padding(.vertical, 16)
                .onTapGesture {
                    GBHaptics.selection()
                    onLoadMore?()
                }
                .accessibilityIdentifier("feed_load_more_btn")
            } else if !projects.isEmpty {
                Text("— 已浏览 \(projects.count) 个项目 · 下拉换一批 —")
                    .font(.system(size: 11.5))
                    .foregroundStyle(GBTheme.tertiaryText)
                    .padding(.vertical, 18)
            }
        }
    }
}

/// Crisp initial loading skeleton matching the 2-column Xiaohongshu waterfall layout.
struct WaterfallSkeletonGrid: View {
    private let leftRatios: [Double] = [1.18, 0.86, 1.02]
    private let rightRatios: [Double] = [0.84, 1.14, 0.92]

    var body: some View {
        VStack(spacing: 10) {
            HStack(spacing: 7) {
                ProgressView().scaleEffect(0.8)
                Text("正在连接 GitHub 拉取实时开源项目...")
                    .font(.system(size: 12.5))
                    .foregroundStyle(GBTheme.secondaryText)
            }
            .padding(.top, 10)

            HStack(alignment: .top, spacing: 9) {
                VStack(spacing: 9) {
                    ForEach(0..<leftRatios.count, id: \.self) { idx in
                        skeletonCard(ratio: leftRatios[idx])
                    }
                }
                .frame(maxWidth: .infinity)

                VStack(spacing: 9) {
                    ForEach(0..<rightRatios.count, id: \.self) { idx in
                        skeletonCard(ratio: rightRatios[idx])
                    }
                }
                .frame(maxWidth: .infinity)
            }
            .padding(.horizontal, 10)
        }
        .padding(.bottom, 24)
        .accessibilityIdentifier("feed_skeleton_loading")
    }

    private func skeletonCard(ratio: Double) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Color.clear
                .aspectRatio(1.0 / ratio, contentMode: .fit)
                .background(GBTheme.pillTrack)

            VStack(alignment: .leading, spacing: 8) {
                RoundedRectangle(cornerRadius: 4)
                    .fill(GBTheme.pillTrack)
                    .frame(height: 13)
                RoundedRectangle(cornerRadius: 4)
                    .fill(GBTheme.pillTrack.opacity(0.75))
                    .frame(width: 96, height: 12)
                HStack {
                    Circle().fill(GBTheme.pillTrack).frame(width: 16, height: 16)
                    RoundedRectangle(cornerRadius: 3).fill(GBTheme.pillTrack).frame(width: 58, height: 10)
                    Spacer()
                }
            }
            .padding(10)
        }
        .background(GBTheme.cardSurface)
        .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 11, style: .continuous)
                .stroke(GBTheme.hairline, lineWidth: 0.7)
        )
    }
}

/// Narrowly scoped leaf text view so live translation arrivals redraw ONLY this 2-line headline, never the whole masonry grid!
private struct TranslatedCardHeadlineView: View {
    let project: RepoProject
    @ObservedObject var translator: TranslationCenter

    var body: some View {
        Text(translator.displayHeadline(for: project))
            .font(.system(size: 13.8, weight: .semibold))
            .foregroundStyle(GBTheme.primaryText)
            .lineLimit(2)
            .multilineTextAlignment(.leading)
            .lineSpacing(2)
            .frame(maxWidth: .infinity, alignment: .leading)
            .onChange(of: translator.isAutoTranslateEnabled) { enabled in
                if enabled {
                    translator.request(project)
                }
            }
    }
}

/// Individual Xiaohongshu Project Waterfall Card with live stars-gained badge, language tag & accessible 44pt like target.
struct ProjectWaterfallCardView: View {
    let project: RepoProject
    let translator: TranslationCenter
    let isLiked: Bool
    let onToggleLike: () -> Void
    let onTapCard: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Button(action: onTapCard) {
                ZStack {
                    Color.clear
                        .aspectRatio(1.0 / max(0.74, min(1.32, project.coverHeightRatio)), contentMode: .fit)
                        .overlay {
                            ProjectPosterArtworkView(project: project)
                        }
                        .clipped()

                    VStack {
                        HStack(alignment: .top, spacing: 4) {
                            if let trend = project.starsTodayText, !trend.isEmpty {
                                HStack(spacing: 2.5) {
                                    Image(systemName: "flame.fill")
                                        .font(.system(size: 8.5, weight: .bold))
                                    Text(trend)
                                        .font(.system(size: 9.5, weight: .bold, design: .rounded))
                                        .lineLimit(1)
                                }
                                .foregroundStyle(.white)
                                .padding(.horizontal, 6.5)
                                .padding(.vertical, 3)
                                .background(Capsule().fill(GBTheme.brandRed.opacity(0.92)))
                            }

                            Spacer(minLength: 4)

                            HStack(spacing: 3) {
                                Image(systemName: "star.fill")
                                    .font(.system(size: 9.5, weight: .bold))
                                    .foregroundStyle(.white)
                                Text(project.formattedStars)
                                    .font(.system(size: 10.5, weight: .bold, design: .rounded))
                                    .foregroundStyle(.white)
                            }
                            .padding(.horizontal, 7.5)
                            .padding(.vertical, 3.5)
                            .background(Capsule().fill(Color.black.opacity(0.50)))
                        }
                        .padding(7)

                        Spacer()
                    }
                }
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("card_cover_\(project.id)")

            VStack(alignment: .leading, spacing: 7) {
                Button(action: onTapCard) {
                    TranslatedCardHeadlineView(project: project, translator: translator)
                }
                .buttonStyle(.plain)

                HStack(spacing: 5) {
                    Button(action: onTapCard) {
                        HStack(spacing: 5) {
                            OwnerMiniAvatarView(owner: project.owner, avatarURL: project.ownerAvatarURL, size: 17)
                            Text(project.owner)
                                .font(.system(size: 11.5, weight: .regular))
                                .foregroundStyle(GBTheme.secondaryText)
                                .lineLimit(1)
                            if !project.language.isEmpty && project.language != "其他" && project.language != "开源" {
                                Text("·")
                                    .font(.system(size: 10))
                                    .foregroundStyle(GBTheme.tertiaryText)
                                Text(project.language)
                                    .font(.system(size: 10.5, weight: .medium))
                                    .foregroundStyle(GBTheme.tertiaryText)
                                    .lineLimit(1)
                            }
                        }
                    }
                    .buttonStyle(.plain)

                    Spacer(minLength: 2)

                    Button {
                        GBHaptics.impact(.light)
                        onToggleLike()
                    } label: {
                        Image(systemName: isLiked ? "heart.fill" : "heart")
                            .font(.system(size: 14, weight: .medium))
                            .foregroundStyle(isLiked ? GBTheme.brandRed : GBTheme.secondaryText)
                            .frame(width: 44, height: 32, alignment: .trailing)
                            .contentShape(Rectangle().inset(by: -6))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(isLiked ? "取消喜欢 \(project.name)" : "喜欢 \(project.name)")
                    .accessibilityHint("切换项目的喜欢状态")
                    .accessibilityIdentifier("like_btn_\(project.id)")
                }
            }
            .padding(.horizontal, 10)
            .padding(.top, 9)
            .padding(.bottom, 7)
        }
        .background(GBTheme.cardSurface)
        .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 11, style: .continuous)
                .stroke(GBTheme.hairline, lineWidth: 0.75)
        )
    }
}

/// Reusable non-blocking status/error notice strip with one-tap retry.
struct FeedNoticeBannerView: View {
    let message: String
    let isError: Bool
    var retryTitle: String = "重试"
    var onRetry: (() -> Void)? = nil

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: isError ? "exclamationmark.triangle.fill" : "checkmark.circle.fill")
                .font(.system(size: 13.5, weight: .semibold))
                .foregroundStyle(isError ? GBTheme.brandRed : Color.green)

            Text(message)
                .font(.system(size: 12.5, weight: .medium))
                .foregroundStyle(GBTheme.primaryText)
                .lineLimit(2)

            Spacer(minLength: 6)

            if let onRetry {
                Button {
                    GBHaptics.selection()
                    onRetry()
                } label: {
                    Text(retryTitle)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4.5)
                        .background(Capsule().fill(GBTheme.brandRed))
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(isError ? GBTheme.brandRed.opacity(0.09) : GBTheme.cardSurface)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .stroke(isError ? GBTheme.brandRed.opacity(0.22) : GBTheme.hairline, lineWidth: 0.8)
        )
        .padding(.horizontal, 10)
        .padding(.top, 8)
    }
}

/// Compact one-tap built-in translation toggle pill (`中` / `原`) usable in top navigation bars.
struct BuiltInTranslateToggleButton: View {
    @ObservedObject var translator: TranslationCenter

    var body: some View {
        Button {
            GBHaptics.selection()
            translator.isAutoTranslateEnabled.toggle()
        } label: {
            HStack(spacing: 3) {
                Image(systemName: "translate")
                    .font(.system(size: 11.5, weight: .semibold))
                Text(translator.isAutoTranslateEnabled ? "中" : "原")
                    .font(.system(size: 11.5, weight: .bold))
            }
            .foregroundStyle(translator.isAutoTranslateEnabled ? GBTheme.brandRed : GBTheme.secondaryText)
            .padding(.horizontal, 8)
            .frame(height: 28)
            .background(
                Capsule().fill(translator.isAutoTranslateEnabled ? GBTheme.brandRed.opacity(0.11) : GBTheme.pillTrack)
            )
            .frame(minWidth: 40, minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(translator.isAutoTranslateEnabled ? "关闭自动中文翻译" : "开启自动中文翻译")
        .accessibilityIdentifier("global_translate_toggle_btn")
    }
}

struct OwnerMiniAvatarView: View {
    let owner: String
    let avatarURL: String?
    let size: CGFloat

    var body: some View {
        switch owner.lowercased() {
        case "mochidiffusion":
            ZStack {
                RoundedRectangle(cornerRadius: size * 0.28, style: .continuous)
                    .fill(Color(red: 0.44, green: 0.46, blue: 0.50))
                Image(systemName: "cat.fill")
                    .font(.system(size: size * 0.56, weight: .bold))
                    .foregroundStyle(.white)
            }
            .frame(width: size, height: size)

        case "localsend":
            ZStack {
                Circle().fill(Color(red: 0.86, green: 0.96, blue: 0.95))
                Image(systemName: "dot.radiowaves.left.and.right")
                    .font(.system(size: size * 0.54, weight: .bold))
                    .foregroundStyle(Color(red: 0.14, green: 0.47, blue: 0.45))
            }
            .frame(width: size, height: size)

        case "codeeditapp":
            ZStack {
                RoundedRectangle(cornerRadius: size * 0.28, style: .continuous)
                    .fill(Color(red: 0.16, green: 0.52, blue: 0.96))
                Image(systemName: "pencil.line")
                    .font(.system(size: size * 0.54, weight: .bold))
                    .foregroundStyle(.white)
            }
            .frame(width: size, height: size)

        case "excalidraw":
            ZStack {
                RoundedRectangle(cornerRadius: size * 0.28, style: .continuous)
                    .fill(Color(red: 0.93, green: 0.92, blue: 0.99))
                Image(systemName: "scribble.variable")
                    .font(.system(size: size * 0.56, weight: .bold))
                    .foregroundStyle(Color(red: 0.41, green: 0.39, blue: 0.86))
            }
            .frame(width: size, height: size)

        default:
            CachedRemoteImageView(urlString: avatarURL, maxDimension: 80) {
                ZStack {
                    RoundedRectangle(cornerRadius: size * 0.28, style: .continuous)
                        .fill(GBTheme.pillTrack)
                    Text(String(owner.prefix(1)).uppercased())
                        .font(.system(size: size * 0.56, weight: .bold, design: .rounded))
                        .foregroundStyle(GBTheme.secondaryText)
                }
            }
            .frame(width: size, height: size)
            .clipShape(RoundedRectangle(cornerRadius: size * 0.28, style: .continuous))
        }
    }
}

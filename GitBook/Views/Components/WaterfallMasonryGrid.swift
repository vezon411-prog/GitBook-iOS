import SwiftUI

/// True 2-Column Height-Balanced Xiaohongshu Waterfall Masonry Grid with Infinite Pagination & On-Device Translation.
struct WaterfallMasonryGrid: View {
    let projects: [RepoProject]
    @ObservedObject var translator: TranslationCenter
    let isLikedProvider: (String) -> Bool
    let onToggleLike: (RepoProject) -> Void
    let onSelectProject: (RepoProject) -> Void
    var hasMore: Bool = false
    var isLoadingMore: Bool = false
    var loadMoreError: String? = nil
    var onLoadMore: (() -> Void)? = nil

    private var splitColumns: (left: [RepoProject], right: [RepoProject]) {
        var left: [RepoProject] = []
        var right: [RepoProject] = []
        var leftHeight: Double = 0
        var rightHeight: Double = 0

        for proj in projects {
            let textExtra = proj.chineseHeadline.count > 14 ? 0.34 : 0.24
            let est = proj.coverHeightRatio + textExtra
            if leftHeight <= rightHeight {
                left.append(proj)
                leftHeight += est
            } else {
                right.append(proj)
                rightHeight += est
            }
        }
        return (left, right)
    }

    private var tailTriggerIDs: Set<String> {
        Set(projects.suffix(4).map(\.id))
    }

    var body: some View {
        let cols = splitColumns
        let triggerIDs = tailTriggerIDs

        VStack(spacing: 0) {
            HStack(alignment: .top, spacing: 9) {
                LazyVStack(spacing: 9) {
                    ForEach(cols.left) { project in
                        cardRow(project: project, isTail: triggerIDs.contains(project.id))
                    }
                }
                .frame(maxWidth: .infinity)

                LazyVStack(spacing: 9) {
                    ForEach(cols.right) { project in
                        cardRow(project: project, isTail: triggerIDs.contains(project.id))
                    }
                }
                .frame(maxWidth: .infinity)
            }
            .padding(.horizontal, 10)
            .padding(.top, 8)

            paginationFooter
        }
        .padding(.bottom, 22)
    }

    private func cardRow(project: RepoProject, isTail: Bool) -> some View {
        ProjectWaterfallCardView(
            project: project,
            headline: translator.displayHeadline(for: project),
            isLiked: isLikedProvider(project.id),
            onToggleLike: { onToggleLike(project) },
            onTapCard: { onSelectProject(project) }
        )
        .onAppear {
            translator.request(project)
            if isTail && hasMore && !isLoadingMore {
                onLoadMore?()
            }
        }
    }

    @ViewBuilder
    private var paginationFooter: some View {
        if onLoadMore != nil {
            if isLoadingMore {
                HStack(spacing: 8) {
                    ProgressView().scaleEffect(0.85)
                    Text("正在从 GitHub 加载更多项目...")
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
                        Text("点击重试加载更多")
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
                Button {
                    GBHaptics.selection()
                    onLoadMore?()
                } label: {
                    Text("加载更多 GitHub 开源项目")
                        .font(.system(size: 12.5, weight: .medium))
                        .foregroundStyle(GBTheme.secondaryText)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 8)
                        .background(Capsule().fill(GBTheme.cardSurface))
                        .overlay(Capsule().stroke(GBTheme.hairline, lineWidth: 0.8))
                }
                .buttonStyle(.plain)
                .padding(.vertical, 16)
                .accessibilityIdentifier("feed_load_more_btn")
            } else if !projects.isEmpty {
                Text("— 已展示全部 \(projects.count) 个项目 · 下拉换一批 —")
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

/// Individual Xiaohongshu Project Waterfall Card with live stars-gained badge, language tag & accessible 44pt like target.
struct ProjectWaterfallCardView: View {
    let project: RepoProject
    let headline: String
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
                    Text(headline)
                        .font(.system(size: 13.8, weight: .semibold))
                        .foregroundStyle(GBTheme.primaryText)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)
                        .lineSpacing(2)
                        .frame(maxWidth: .infinity, alignment: .leading)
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
                .stroke(GBTheme.hairline, lineWidth: 0.7)
        )
        .shadow(color: .black.opacity(0.03), radius: 4, x: 0, y: 2)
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

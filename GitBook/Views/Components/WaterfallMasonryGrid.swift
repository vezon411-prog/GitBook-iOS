import SwiftUI

/// True 2-Column Height-Balanced Xiaohongshu Waterfall Masonry Grid.
struct WaterfallMasonryGrid: View {
    let projects: [RepoProject]
    let isLikedProvider: (String) -> Bool
    let onToggleLike: (RepoProject) -> Void
    let onSelectProject: (RepoProject) -> Void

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

    var body: some View {
        let cols = splitColumns
        HStack(alignment: .top, spacing: 9) {
            LazyVStack(spacing: 9) {
                ForEach(cols.left) { project in
                    ProjectWaterfallCardView(
                        project: project,
                        isLiked: isLikedProvider(project.id),
                        onToggleLike: { onToggleLike(project) },
                        onTapCard: { onSelectProject(project) }
                    )
                }
            }
            .frame(maxWidth: .infinity)

            LazyVStack(spacing: 9) {
                ForEach(cols.right) { project in
                    ProjectWaterfallCardView(
                        project: project,
                        isLiked: isLikedProvider(project.id),
                        onToggleLike: { onToggleLike(project) },
                        onTapCard: { onSelectProject(project) }
                    )
                }
            }
            .frame(maxWidth: .infinity)
        }
        .padding(.horizontal, 10)
        .padding(.top, 8)
        .padding(.bottom, 24)
    }
}

/// Individual Xiaohongshu Project Waterfall Card (exact match to f_008.png & f_013.png).
struct ProjectWaterfallCardView: View {
    let project: RepoProject
    let isLiked: Bool
    let onToggleLike: () -> Void
    let onTapCard: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Cover Poster + Top-Right Frosted Star Capsule (`★ 104.6k`)
            Button(action: onTapCard) {
                ZStack(alignment: .topTrailing) {
                    Color.clear
                        .aspectRatio(1.0 / max(0.75, min(1.35, project.coverHeightRatio)), contentMode: .fit)
                        .overlay {
                            ProjectPosterArtworkView(project: project)
                        }
                        .clipped()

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
                    .background(Capsule().fill(Color.black.opacity(0.46)))
                    .padding(8)
                }
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("card_cover_\(project.id)")

            // Card Text & Author/Like Footer
            VStack(alignment: .leading, spacing: 8) {
                Button(action: onTapCard) {
                    Text(project.chineseHeadline)
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(GBTheme.primaryText)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)
                        .lineSpacing(2)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .buttonStyle(.plain)

                HStack(spacing: 6) {
                    Button(action: onTapCard) {
                        HStack(spacing: 5) {
                            OwnerMiniAvatarView(owner: project.owner, avatarURL: project.ownerAvatarURL, size: 17)
                            Text(project.owner)
                                .font(.system(size: 11.5, weight: .regular))
                                .foregroundStyle(GBTheme.secondaryText)
                                .lineLimit(1)
                        }
                    }
                    .buttonStyle(.plain)

                    Spacer(minLength: 4)

                    // 44x44 HIG accessible like target while keeping compact card footer height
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
            .padding(.bottom, 8)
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

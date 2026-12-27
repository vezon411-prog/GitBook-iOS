import SwiftUI
import UIKit

/// High-craft procedural & live remote poster cover engine (real README screenshots -> GitHub OpenGraph -> deterministic pastel fallback).
struct ProjectPosterArtworkView: View {
    let project: RepoProject

    var body: some View {
        switch project.posterPreset {
        case .mochiAnimeSunset:
            GeometryReader { geo in
                mochiSunsetPoster(width: geo.size.width, height: geo.size.height)
                    .frame(width: geo.size.width, height: geo.size.height)
                    .clipped()
            }
        case .localSendMintRadar:
            GeometryReader { geo in
                localSendPoster(width: geo.size.width, height: geo.size.height)
                    .frame(width: geo.size.width, height: geo.size.height)
                    .clipped()
            }
        case .codeEditPurpleIDE:
            GeometryReader { geo in
                codeEditPoster(width: geo.size.width, height: geo.size.height)
                    .frame(width: geo.size.width, height: geo.size.height)
                    .clipped()
            }
        case .excalidrawSketchFlow:
            GeometryReader { geo in
                excalidrawPoster(width: geo.size.width, height: geo.size.height)
                    .frame(width: geo.size.width, height: geo.size.height)
                    .clipped()
            }
        case .buildYourOwnXPeach:
            pastelRankingPoster(
                topLeft: Color(red: 0.98, green: 0.90, blue: 0.85),
                bottomRight: Color(red: 0.97, green: 0.82, blue: 0.88),
                badgeBg: Color(red: 0.08, green: 0.13, blue: 0.17),
                badgeFg: .white,
                symbol: "chevron.down.square",
                customMonogram: nil,
                title: "build-your-own-x"
            )
        case .awesomeDogLavender:
            pastelRankingPoster(
                topLeft: Color(red: 0.88, green: 0.96, blue: 0.96),
                bottomRight: Color(red: 0.93, green: 0.84, blue: 0.96),
                badgeBg: Color.white,
                badgeFg: Color(red: 0.22, green: 0.22, blue: 0.26),
                symbol: "sparkles",
                customMonogram: nil,
                title: "awesome",
                useAvatarCircle: true
            )
        case .reaMintLilac:
            pastelRankingPoster(
                topLeft: Color(red: 0.88, green: 0.95, blue: 0.96),
                bottomRight: Color(red: 0.92, green: 0.85, blue: 0.96),
                badgeBg: Color.white,
                badgeFg: Color(red: 0.10, green: 0.11, blue: 0.14),
                symbol: nil,
                customMonogram: "M",
                title: "rea"
            )
        case .publicApisSkyLavender:
            pastelRankingPoster(
                topLeft: Color(red: 0.85, green: 0.95, blue: 0.95),
                bottomRight: Color(red: 0.91, green: 0.82, blue: 0.96),
                badgeBg: Color.white,
                badgeFg: Color(red: 0.44, green: 0.74, blue: 0.84),
                symbol: "cube.fill",
                customMonogram: nil,
                title: "public-apis"
            )
        case .freeBooksPeach:
            pastelRankingPoster(
                topLeft: Color(red: 0.99, green: 0.91, blue: 0.85),
                bottomRight: Color(red: 0.96, green: 0.83, blue: 0.88),
                badgeBg: Color.white,
                badgeFg: Color(red: 0.25, green: 0.46, blue: 0.65),
                symbol: "books.vertical.fill",
                customMonogram: nil,
                title: "free-programming-books",
                compactTitle: true
            )
        case .freeCodeCampRose:
            pastelRankingPoster(
                topLeft: Color(red: 0.99, green: 0.91, blue: 0.86),
                bottomRight: Color(red: 0.97, green: 0.81, blue: 0.87),
                badgeBg: Color(red: 0.05, green: 0.06, blue: 0.14),
                badgeFg: .white,
                symbol: "flame.fill",
                customMonogram: nil,
                title: "freeCodeCamp"
            )
        case .dynamicPastel:
            LiveRepoCoverArtworkView(project: project)
        }
    }

    // MARK: - 1. Mochi Diffusion Sunset Illustration Poster

    @ViewBuilder
    private func mochiSunsetPoster(width: CGFloat, height: CGFloat) -> some View {
        ZStack(alignment: .bottomLeading) {
            LinearGradient(
                colors: [
                    Color(red: 0.14, green: 0.24, blue: 0.45),
                    Color(red: 0.56, green: 0.34, blue: 0.36),
                    Color(red: 0.96, green: 0.62, blue: 0.32),
                    Color(red: 0.99, green: 0.82, blue: 0.48),
                    Color(red: 0.14, green: 0.18, blue: 0.28)
                ],
                startPoint: .topTrailing,
                endPoint: .bottomLeading
            )

            ZStack {
                Circle()
                    .fill(Color(red: 1.0, green: 0.91, blue: 0.68).opacity(0.85))
                    .frame(width: width * 0.46, height: width * 0.46)
                    .offset(x: -width * 0.28, y: -height * 0.16)
                Circle()
                    .fill(Color(red: 0.99, green: 0.75, blue: 0.44).opacity(0.82))
                    .frame(width: width * 0.54, height: width * 0.54)
                    .offset(x: -width * 0.18, y: -height * 0.02)
                Circle()
                    .fill(Color(red: 0.94, green: 0.50, blue: 0.30).opacity(0.75))
                    .frame(width: width * 0.48, height: width * 0.48)
                    .offset(x: -width * 0.25, y: height * 0.12)
            }
            .blur(radius: 6)

            Canvas { ctx, size in
                let w = size.width
                let h = size.height

                var jacket = Path()
                jacket.move(to: CGPoint(x: w * 0.24, y: h))
                jacket.addQuadCurve(
                    to: CGPoint(x: w * 0.56, y: h * 0.63),
                    control: CGPoint(x: w * 0.32, y: h * 0.72)
                )
                jacket.addQuadCurve(
                    to: CGPoint(x: w * 0.96, y: h * 0.72),
                    control: CGPoint(x: w * 0.78, y: h * 0.62)
                )
                jacket.addLine(to: CGPoint(x: w, y: h))
                jacket.closeSubpath()
                ctx.fill(
                    jacket,
                    with: .linearGradient(
                        Gradient(colors: [Color(red: 0.78, green: 0.23, blue: 0.19), Color(red: 0.32, green: 0.09, blue: 0.12)]),
                        startPoint: CGPoint(x: w * 0.35, y: h * 0.65),
                        endPoint: CGPoint(x: w * 0.9, y: h)
                    )
                )

                let neckRect = CGRect(x: w * 0.53, y: h * 0.50, width: w * 0.13, height: h * 0.17)
                ctx.fill(Path(roundedRect: neckRect, cornerRadius: 8), with: .color(Color(red: 0.93, green: 0.71, blue: 0.56)))

                var face = Path()
                face.addEllipse(in: CGRect(x: w * 0.43, y: h * 0.30, width: w * 0.28, height: h * 0.27))
                ctx.fill(face, with: .color(Color(red: 0.97, green: 0.79, blue: 0.64)))

                var hair = Path()
                hair.addEllipse(in: CGRect(x: w * 0.42, y: h * 0.23, width: w * 0.42, height: h * 0.31))
                hair.addEllipse(in: CGRect(x: w * 0.55, y: h * 0.28, width: w * 0.33, height: h * 0.28))
                ctx.fill(hair, with: .color(Color(red: 0.12, green: 0.14, blue: 0.22)))

                var band = Path()
                band.move(to: CGPoint(x: w * 0.56, y: h * 0.24))
                band.addQuadCurve(
                    to: CGPoint(x: w * 0.66, y: h * 0.44),
                    control: CGPoint(x: w * 0.68, y: h * 0.29)
                )
                ctx.stroke(band, with: .color(Color(red: 0.94, green: 0.86, blue: 0.75)), lineWidth: 4.5)

                let cupOuter = CGRect(x: w * 0.57, y: h * 0.38, width: w * 0.17, height: w * 0.20)
                ctx.fill(Path(ellipseIn: cupOuter), with: .color(Color(red: 0.95, green: 0.86, blue: 0.74)))
                ctx.stroke(Path(ellipseIn: cupOuter), with: .color(Color(red: 0.66, green: 0.32, blue: 0.22)), lineWidth: 2.4)
            }

            LinearGradient(
                colors: [.clear, .black.opacity(0.76)],
                startPoint: .center,
                endPoint: .bottom
            )
            .frame(height: height * 0.38)

            Text("Mochi Diffusion")
                .font(.system(size: 16.5, weight: .bold, design: .rounded))
                .foregroundStyle(.white)
                .shadow(color: .black.opacity(0.45), radius: 3, x: 0, y: 1)
                .padding(.horizontal, 10)
                .padding(.bottom, 10)
        }
    }

    // MARK: - 2. LocalSend Mint Radar Poster

    @ViewBuilder
    private func localSendPoster(width: CGFloat, height: CGFloat) -> some View {
        ZStack {
            LinearGradient(
                colors: [
                    Color(red: 0.74, green: 0.94, blue: 0.91),
                    Color(red: 0.85, green: 0.97, blue: 0.95)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

            Circle()
                .stroke(Color.white.opacity(0.55), lineWidth: 1.4)
                .frame(width: width * 0.82, height: width * 0.82)

            Image(systemName: "paperplane.fill")
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(Color.white.opacity(0.92))
                .offset(x: width * 0.33, y: -height * 0.06)

            Image(systemName: "doc.fill")
                .font(.system(size: 14))
                .foregroundStyle(Color.white.opacity(0.88))
                .rotationEffect(.degrees(-14))
                .offset(x: -width * 0.33, y: -height * 0.14)

            VStack(spacing: 10) {
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(.white)
                    .frame(width: 58, height: 58)
                    .shadow(color: Color(red: 0.12, green: 0.44, blue: 0.40).opacity(0.12), radius: 6, x: 0, y: 3)
                    .overlay {
                        ZStack {
                            Circle()
                                .stroke(
                                    Color(red: 0.14, green: 0.47, blue: 0.45),
                                    style: StrokeStyle(lineWidth: 3.2, lineCap: .round, dash: [7, 5])
                                )
                                .frame(width: 38, height: 38)
                            Circle()
                                .fill(Color(red: 0.14, green: 0.47, blue: 0.45))
                                .frame(width: 20, height: 20)
                        }
                    }

                Text("LocalSend")
                    .font(.system(size: 19, weight: .heavy, design: .rounded))
                    .foregroundStyle(Color(red: 0.09, green: 0.27, blue: 0.26))
            }
            .offset(y: 6)
        }
    }

    // MARK: - 3. CodeEdit Purple macOS IDE Poster

    @ViewBuilder
    private func codeEditPoster(width: CGFloat, height: CGFloat) -> some View {
        ZStack(alignment: .bottom) {
            LinearGradient(
                colors: [
                    Color(red: 0.13, green: 0.14, blue: 0.39),
                    Color(red: 0.35, green: 0.26, blue: 0.72),
                    Color(red: 0.65, green: 0.24, blue: 0.85)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

            VStack(spacing: 10) {
                HStack(spacing: 7) {
                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: [Color(red: 0.22, green: 0.64, blue: 1.0), Color(red: 0.11, green: 0.39, blue: 0.92)],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                        .frame(width: 26, height: 26)
                        .overlay {
                            Image(systemName: "pencil.and.outline")
                                .font(.system(size: 13, weight: .bold))
                                .foregroundStyle(.white)
                        }

                    Text("CodeEdit")
                        .font(.system(size: 17.5, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)
                }
                .padding(.top, 22)

                VStack(alignment: .leading, spacing: 5) {
                    HStack(spacing: 4) {
                        Circle().fill(Color.red.opacity(0.85)).frame(width: 5, height: 5)
                        Circle().fill(Color.yellow.opacity(0.85)).frame(width: 5, height: 5)
                        Circle().fill(Color.green.opacity(0.85)).frame(width: 5, height: 5)
                        Spacer()
                    }
                    HStack(alignment: .top, spacing: 6) {
                        VStack(alignment: .leading, spacing: 4) {
                            RoundedRectangle(cornerRadius: 1.5).fill(Color.white.opacity(0.22)).frame(width: 24, height: 3.5)
                            RoundedRectangle(cornerRadius: 1.5).fill(Color.blue.opacity(0.55)).frame(width: 28, height: 3.5)
                            RoundedRectangle(cornerRadius: 1.5).fill(Color.white.opacity(0.18)).frame(width: 20, height: 3.5)
                            RoundedRectangle(cornerRadius: 1.5).fill(Color.white.opacity(0.18)).frame(width: 25, height: 3.5)
                        }
                        Divider().background(Color.white.opacity(0.12))
                        VStack(alignment: .leading, spacing: 4) {
                            HStack(spacing: 4) {
                                Capsule().fill(Color.pink.opacity(0.8)).frame(width: 20, height: 3.5)
                                Capsule().fill(Color.cyan.opacity(0.8)).frame(width: 34, height: 3.5)
                            }
                            HStack(spacing: 4) {
                                Capsule().fill(Color.purple.opacity(0.8)).frame(width: 14, height: 3.5)
                                Capsule().fill(Color.green.opacity(0.75)).frame(width: 42, height: 3.5)
                            }
                            Capsule().fill(Color.white.opacity(0.32)).frame(width: 54, height: 3.5)
                            HStack(spacing: 4) {
                                Capsule().fill(Color.orange.opacity(0.8)).frame(width: 24, height: 3.5)
                                Capsule().fill(Color.white.opacity(0.45)).frame(width: 28, height: 3.5)
                            }
                            Capsule().fill(Color.cyan.opacity(0.65)).frame(width: 40, height: 3.5)
                        }
                    }
                }
                .padding(8)
                .frame(width: width * 0.86, height: height * 0.50)
                .background(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(Color(red: 0.10, green: 0.11, blue: 0.15))
                        .shadow(color: .black.opacity(0.4), radius: 6, x: 0, y: 3)
                )
            }
        }
    }

    // MARK: - 4. Excalidraw Hand-Drawn Flowchart Poster

    @ViewBuilder
    private func excalidrawPoster(width: CGFloat, height: CGFloat) -> some View {
        ZStack {
            LinearGradient(
                colors: [
                    Color(red: 0.96, green: 0.95, blue: 0.99),
                    Color(red: 0.92, green: 0.91, blue: 0.98)
                ],
                startPoint: .top,
                endPoint: .bottom
            )

            VStack(spacing: 8) {
                HStack(spacing: 5) {
                    Image(systemName: "scribble.variable")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(Color(red: 0.41, green: 0.39, blue: 0.86))
                    Text("Excalidraw")
                        .font(.system(size: 15.5, weight: .heavy, design: .rounded))
                        .foregroundStyle(Color(red: 0.12, green: 0.12, blue: 0.16))
                }
                .padding(.top, 14)

                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(Color.white)
                    .frame(width: width * 0.86, height: height * 0.54)
                    .shadow(color: .black.opacity(0.06), radius: 4, x: 0, y: 2)
                    .overlay {
                        HStack(spacing: 8) {
                            RoundedRectangle(cornerRadius: 4)
                                .fill(Color(red: 1.0, green: 0.95, blue: 0.68))
                                .frame(width: 26, height: 22)
                                .overlay(RoundedRectangle(cornerRadius: 4).stroke(Color.orange.opacity(0.6), lineWidth: 1))

                            Image(systemName: "arrow.right")
                                .font(.system(size: 9, weight: .bold))
                                .foregroundStyle(Color(red: 0.28, green: 0.30, blue: 0.36))

                            VStack(spacing: 6) {
                                RoundedRectangle(cornerRadius: 4)
                                    .fill(Color(red: 0.82, green: 0.92, blue: 1.0))
                                    .frame(width: 28, height: 16)
                                RoundedRectangle(cornerRadius: 4)
                                    .fill(Color(red: 0.98, green: 0.83, blue: 0.88))
                                    .frame(width: 28, height: 16)
                            }

                            Image(systemName: "arrow.right")
                                .font(.system(size: 9, weight: .bold))
                                .foregroundStyle(Color(red: 0.28, green: 0.30, blue: 0.36))

                            RoundedRectangle(cornerRadius: 4)
                                .fill(Color(red: 0.86, green: 0.82, blue: 0.99))
                                .frame(width: 26, height: 22)
                        }
                    }
            }
        }
    }

    // MARK: - 5. Pastel All-Time Ranking Cards

    @ViewBuilder
    private func pastelRankingPoster(
        topLeft: Color,
        bottomRight: Color,
        badgeBg: Color,
        badgeFg: Color,
        symbol: String?,
        customMonogram: String?,
        title: String,
        useAvatarCircle: Bool = false,
        compactTitle: Bool = false
    ) -> some View {
        ZStack {
            LinearGradient(
                colors: [topLeft, bottomRight],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

            VStack(spacing: 10) {
                if useAvatarCircle, let avatarURL = project.ownerAvatarURL {
                    CachedRemoteImageView(urlString: avatarURL, maxDimension: 180) {
                        Circle()
                            .fill(badgeBg)
                            .overlay {
                                Image(systemName: symbol ?? "sparkles")
                                    .font(.system(size: 22, weight: .bold))
                                    .foregroundStyle(badgeFg)
                            }
                    }
                    .frame(width: 56, height: 56)
                    .clipShape(Circle())
                    .overlay(Circle().stroke(Color.white.opacity(0.85), lineWidth: 1.5))
                } else {
                    Circle()
                        .fill(badgeBg)
                        .frame(width: 54, height: 54)
                        .overlay(Circle().stroke(Color.black.opacity(0.05), lineWidth: 0.8))
                        .overlay {
                            if let mono = customMonogram {
                                Text(mono)
                                    .font(.system(size: 24, weight: .bold, design: .rounded))
                                    .foregroundStyle(badgeFg)
                            } else if let symbol {
                                Image(systemName: symbol)
                                    .font(.system(size: 22, weight: .bold))
                                    .foregroundStyle(badgeFg)
                            }
                        }
                }

                Text(title)
                    .font(.system(size: compactTitle ? 12.5 : 16, weight: .heavy, design: .rounded))
                    .foregroundStyle(Color(red: 0.08, green: 0.08, blue: 0.11))
                    .lineLimit(1)
                    .minimumScaleFactor(0.72)
                    .padding(.horizontal, 10)
            }
            .offset(y: 6)
        }
    }
}

// MARK: - Live Repo Cover (120Hz Zero-GeometryReader, Frame-0 Sync Memory Hit, Zero Offscreen Shadow)

private struct LiveRepoCoverArtworkView: View {
    let project: RepoProject

    @State private var readmeImage: UIImage?

    init(project: RepoProject) {
        self.project = project
        if let cachedMedia = ReadmeMediaResolver.cachedSync(project.id),
           let coverURL = cachedMedia.cover,
           let memImg = RemoteImageLoader.cachedMemoryImageSync(for: coverURL, maxPixelDimension: 520) {
            _readmeImage = State(initialValue: memImg)
        } else {
            _readmeImage = State(initialValue: nil)
        }
    }

    private var palette: (Color, Color, Color) {
        let palettes: [(Color, Color, Color)] = [
            (Color(red: 0.87, green: 0.94, blue: 0.99), Color(red: 0.91, green: 0.86, blue: 0.98), Color(red: 0.21, green: 0.45, blue: 0.85)),
            (Color(red: 0.98, green: 0.91, blue: 0.86), Color(red: 0.97, green: 0.83, blue: 0.89), Color(red: 0.82, green: 0.29, blue: 0.38)),
            (Color(red: 0.85, green: 0.96, blue: 0.92), Color(red: 0.88, green: 0.91, blue: 0.99), Color(red: 0.14, green: 0.54, blue: 0.46)),
            (Color(red: 0.94, green: 0.90, blue: 0.99), Color(red: 0.99, green: 0.89, blue: 0.92), Color(red: 0.47, green: 0.30, blue: 0.82)),
            (Color(red: 0.99, green: 0.94, blue: 0.84), Color(red: 0.92, green: 0.95, blue: 0.99), Color(red: 0.72, green: 0.42, blue: 0.12))
        ]
        return palettes[GBStableHash.index(project.id, count: palettes.count)]
    }

    var body: some View {
        Group {
            if let img = readmeImage {
                let aspect = img.size.width / max(1, img.size.height)
                if aspect > 2.15 || aspect < 0.42 {
                    // Wide banner or wordmark (e.g. HERMES-AGENT): fit cleanly inside pastel poster without clipping letters
                    wideBannerPoster(image: img)
                } else {
                    // Real UI screenshot / artwork: full-bleed Xiaohongshu cover with zero GeometryReader & zero shadow pass
                    ZStack(alignment: .bottomLeading) {
                        Color.clear
                            .overlay {
                                Image(uiImage: img)
                                    .resizable()
                                    .scaledToFill()
                            }
                            .clipped()

                        LinearGradient(
                            colors: [.clear, .black.opacity(0.66)],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                        .frame(height: 56)

                        Text(project.name)
                            .font(.system(size: 13.5, weight: .bold, design: .rounded))
                            .foregroundStyle(.white)
                            .lineLimit(1)
                            .padding(.horizontal, 9)
                            .padding(.bottom, 8)
                    }
                }
            } else {
                pastelFallback
            }
        }
        .task(id: project.id) {
            if readmeImage != nil { return }
            let media: ReadmeMedia
            if let syncHit = ReadmeMediaResolver.cachedSync(project.id) {
                media = syncHit
            } else if let cached = await ReadmeMediaResolver.shared.cached(project.id) {
                media = cached
            } else {
                media = await ReadmeMediaResolver.shared.media(for: project, fullScan: false)
            }
            guard !Task.isCancelled, let coverURL = media.cover else { return }
            if let syncImg = RemoteImageLoader.cachedMemoryImageSync(for: coverURL, maxPixelDimension: 520) {
                readmeImage = syncImg
                return
            }
            let loaded = await RemoteImageLoader.shared.loadImage(from: coverURL, maxPixelDimension: 520)
            if !Task.isCancelled, let loaded {
                readmeImage = loaded
            }
        }
    }

    private func wideBannerPoster(image: UIImage) -> some View {
        let pick = palette
        return ZStack {
            LinearGradient(colors: [pick.0, pick.1], startPoint: .topLeading, endPoint: .bottomTrailing)

            VStack(spacing: 10) {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFit()
                    .frame(maxHeight: 86)
                    .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                    .padding(.horizontal, 10)

                Text(project.name)
                    .font(.system(size: 14.5, weight: .heavy, design: .rounded))
                    .foregroundStyle(Color(red: 0.10, green: 0.11, blue: 0.15))
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                    .padding(.horizontal, 10)

                if !project.language.isEmpty && project.language != "其他" {
                    Text(project.language)
                        .font(.system(size: 10.5, weight: .semibold))
                        .foregroundStyle(pick.2)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 2.5)
                        .background(Capsule().fill(Color.white.opacity(0.8)))
                }
            }
            .padding(.top, 18)
        }
    }

    private var pastelFallback: some View {
        let pick = palette

        return ZStack {
            LinearGradient(colors: [pick.0, pick.1], startPoint: .topLeading, endPoint: .bottomTrailing)

            VStack(spacing: 9) {
                CachedRemoteImageView(urlString: project.ownerAvatarURL, maxDimension: 160) {
                    Circle()
                        .fill(.white)
                        .overlay {
                            Text(String(project.name.prefix(1)).uppercased())
                                .font(.system(size: 22, weight: .heavy, design: .rounded))
                                .foregroundStyle(pick.2)
                        }
                }
                .frame(width: 50, height: 50)
                .clipShape(Circle())
                .overlay(Circle().stroke(Color.white.opacity(0.85), lineWidth: 1.5))

                Text(project.name)
                    .font(.system(size: 15.5, weight: .heavy, design: .rounded))
                    .foregroundStyle(Color(red: 0.10, green: 0.11, blue: 0.15))
                    .lineLimit(1)
                    .minimumScaleFactor(0.72)
                    .padding(.horizontal, 10)

                if !project.language.isEmpty && project.language != "其他" {
                    Text(project.language)
                        .font(.system(size: 10.5, weight: .semibold))
                        .foregroundStyle(pick.2)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 2.5)
                        .background(Capsule().fill(Color.white.opacity(0.78)))
                }
            }
            .offset(y: 4)
        }
    }
}

// MARK: - Detail Hero Showcase Window (Supports Real README Screenshots + Curated Showcases)

struct ProjectHeroShowcaseCanvas: View {
    let project: RepoProject
    let slideIndex: Int
    var remoteImageURL: String? = nil

    var body: some View {
        if let remoteImageURL, !remoteImageURL.isEmpty {
            ZStack {
                GBTheme.pillTrack
                CachedRemoteImageView(
                    urlString: remoteImageURL,
                    fallbackURLString: project.openGraphImageURL,
                    maxDimension: 1200,
                    contentMode: .fit
                ) {
                    ProjectPosterArtworkView(project: project)
                }
            }
        } else if project.id == "mochidiffusion/mochidiffusion" {
            mochiMacGalleryWindow
        } else {
            ProjectPosterArtworkView(project: project)
        }
    }

    private var mochiMacGalleryWindow: some View {
        let tilePalettes: [(Color, Color, String)] = [
            (Color(red: 0.15, green: 0.58, blue: 0.68), Color(red: 0.92, green: 0.48, blue: 0.36), "person.crop.artframe"),
            (Color(red: 0.78, green: 0.58, blue: 0.38), Color(red: 0.36, green: 0.25, blue: 0.20), "hare.fill"),
            (Color(red: 0.64, green: 0.72, blue: 0.55), Color(red: 0.22, green: 0.28, blue: 0.32), "figure.walk"),
            (Color(red: 0.38, green: 0.66, blue: 0.54), Color(red: 0.85, green: 0.64, blue: 0.34), "cat.fill"),
            (Color(red: 0.84, green: 0.62, blue: 0.34), Color(red: 0.18, green: 0.30, blue: 0.42), "bird.fill"),
            (Color(red: 0.36, green: 0.44, blue: 0.52), Color(red: 0.16, green: 0.20, blue: 0.25), "pawprint.fill"),
            (Color(red: 0.88, green: 0.44, blue: 0.58), Color(red: 0.34, green: 0.22, blue: 0.38), "tortoise.fill"),
            (Color(red: 0.48, green: 0.34, blue: 0.82), Color(red: 0.20, green: 0.72, blue: 0.78), "sparkles"),
            (Color(red: 0.86, green: 0.54, blue: 0.28), Color(red: 0.22, green: 0.24, blue: 0.30), "leaf.fill")
        ]

        return ZStack {
            Color(red: 0.94, green: 0.95, blue: 0.96)

            VStack(spacing: 0) {
                HStack(spacing: 5) {
                    Circle().fill(Color(red: 1.0, green: 0.37, blue: 0.34)).frame(width: 7, height: 7)
                    Circle().fill(Color(red: 1.0, green: 0.74, blue: 0.18)).frame(width: 7, height: 7)
                    Circle().fill(Color(red: 0.16, green: 0.78, blue: 0.25)).frame(width: 7, height: 7)
                    Text("Mochi Diffusion — Core ML Gallery")
                        .font(.system(size: 8.5, weight: .medium))
                        .foregroundStyle(.white.opacity(0.65))
                        .padding(.leading, 6)
                    Spacer()
                }
                .padding(.horizontal, 10)
                .frame(height: 20)
                .background(Color(red: 0.15, green: 0.16, blue: 0.18))

                HStack(spacing: 1) {
                    VStack(alignment: .leading, spacing: 5) {
                        Text("Prompt")
                            .font(.system(size: 7, weight: .bold))
                            .foregroundStyle(.white.opacity(0.6))
                        RoundedRectangle(cornerRadius: 3)
                            .fill(Color.white.opacity(0.08))
                            .frame(height: 36)
                            .overlay(alignment: .topLeading) {
                                Text("cinematic golden sunset, studio portrait, oil illustration")
                                    .font(.system(size: 5.5))
                                    .foregroundStyle(.white.opacity(0.75))
                                    .padding(3)
                            }
                        HStack {
                            Spacer()
                            Text("Generate")
                                .font(.system(size: 6, weight: .bold))
                                .foregroundStyle(.black)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2.5)
                                .background(Capsule().fill(Color(red: 0.96, green: 0.78, blue: 0.26)))
                        }
                        ForEach(0..<4, id: \.self) { _ in
                            RoundedRectangle(cornerRadius: 2)
                                .fill(Color.white.opacity(0.11))
                                .frame(height: 6)
                        }
                        Spacer()
                    }
                    .padding(6)
                    .frame(width: 74)
                    .background(Color(red: 0.12, green: 0.13, blue: 0.15))

                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 4), count: 3), spacing: 4) {
                        ForEach(0..<9, id: \.self) { idx in
                            let item = tilePalettes[(idx + slideIndex) % tilePalettes.count]
                            RoundedRectangle(cornerRadius: 3)
                                .fill(
                                    LinearGradient(colors: [item.0, item.1], startPoint: .topLeading, endPoint: .bottomTrailing)
                                )
                                .aspectRatio(1.0, contentMode: .fit)
                                .overlay {
                                    Image(systemName: item.2)
                                        .font(.system(size: 16, weight: .semibold))
                                        .foregroundStyle(.white.opacity(0.88))
                                }
                                .overlay {
                                    if idx == 4 {
                                        RoundedRectangle(cornerRadius: 3)
                                            .stroke(Color(red: 0.98, green: 0.80, blue: 0.28), lineWidth: 1.8)
                                    }
                                }
                        }
                    }
                    .padding(6)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(Color(red: 0.09, green: 0.10, blue: 0.12))

                    VStack(alignment: .leading, spacing: 5) {
                        RoundedRectangle(cornerRadius: 4)
                            .fill(
                                LinearGradient(
                                    colors: [Color(red: 0.84, green: 0.62, blue: 0.34), Color(red: 0.18, green: 0.30, blue: 0.42)],
                                    startPoint: .top,
                                    endPoint: .bottom
                                )
                            )
                            .frame(height: 62)
                            .overlay {
                                Image(systemName: "bird.fill")
                                    .font(.system(size: 22))
                                    .foregroundStyle(.white.opacity(0.92))
                            }

                        Text("Apple Neural Engine\nModel: SD-2.1-CoreML\nSteps: 28 · Guidance: 7.5\nSeed: 391847201")
                            .font(.system(size: 5.8, design: .monospaced))
                            .foregroundStyle(.white.opacity(0.72))
                            .lineSpacing(1.5)
                        Spacer()
                    }
                    .padding(6)
                    .frame(width: 86)
                    .background(Color(red: 0.12, green: 0.13, blue: 0.15))
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
            .shadow(color: .black.opacity(0.22), radius: 10, x: 0, y: 4)
            .padding(12)
        }
    }
}

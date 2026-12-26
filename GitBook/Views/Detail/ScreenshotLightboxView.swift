import SwiftUI

/// Full-Screen Pinch-to-Zoom, Swipeable Multi-Image & Double-Tap Screenshot Lightbox ("放大项目截图")
struct ScreenshotLightboxView: View {
    let project: RepoProject
    let initialIndex: Int
    var galleryURLs: [String] = []
    @Environment(\.dismiss) private var dismiss

    @State private var activeIndex: Int
    @State private var scale: CGFloat = 1.0
    @State private var baseScale: CGFloat = 1.0
    @State private var offset: CGSize = .zero
    @State private var baseOffset: CGSize = .zero

    init(project: RepoProject, initialIndex: Int, galleryURLs: [String] = []) {
        self.project = project
        self.initialIndex = initialIndex
        self.galleryURLs = galleryURLs
        _activeIndex = State(initialValue: max(0, initialIndex))
    }

    private var totalSlides: Int {
        if !galleryURLs.isEmpty { return galleryURLs.count }
        return max(1, project.screenshots.count)
    }

    private func clampedOffset(_ candidate: CGSize, for currentScale: CGFloat, viewport: CGSize) -> CGSize {
        guard currentScale > 1.01 else { return .zero }
        let maxX = max(0, (viewport.width * (currentScale - 1.0)) * 0.5)
        let maxY = max(0, (viewport.height * 0.65 * (currentScale - 1.0)) * 0.5)
        return CGSize(
            width: min(maxX, max(-maxX, candidate.width)),
            height: min(maxY, max(-maxY, candidate.height))
        )
    }

    private func resetZoom() {
        scale = 1.0
        baseScale = 1.0
        offset = .zero
        baseOffset = .zero
    }

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .top) {
                Color.black.ignoresSafeArea()

                VStack(spacing: 16) {
                    Spacer(minLength: 48)

                    Group {
                        if totalSlides > 1 && scale <= 1.02 {
                            TabView(selection: $activeIndex) {
                                ForEach(0..<totalSlides, id: \.self) { idx in
                                    zoomableCanvas(index: idx, viewport: geo.size)
                                        .tag(idx)
                                }
                            }
                            .tabViewStyle(.page(indexDisplayMode: .automatic))
                        } else {
                            zoomableCanvas(index: activeIndex, viewport: geo.size)
                        }
                    }
                    .frame(maxWidth: .infinity, maxHeight: geo.size.height * 0.72)

                    if galleryURLs.isEmpty,
                       project.screenshots.indices.contains(activeIndex) {
                        let slide = project.screenshots[activeIndex]
                        VStack(spacing: 5) {
                            Text(slide.title)
                                .font(.system(size: 15, weight: .semibold))
                                .foregroundStyle(.white)
                            Text(slide.caption)
                                .font(.system(size: 12.5))
                                .foregroundStyle(.white.opacity(0.72))
                                .multilineTextAlignment(.center)
                                .padding(.horizontal, 28)
                        }
                    } else {
                        Text(totalSlides > 1 ? "左右滑动切换截图 · 双指捏合或双击放大" : "双指捏合或双击可放大查看细节")
                            .font(.system(size: 12.5))
                            .foregroundStyle(.white.opacity(0.68))
                    }

                    Spacer(minLength: 24)
                }

                // Top Overlay Controls (Slide Counter + Close Button)
                HStack {
                    if totalSlides > 1 {
                        Text("\(min(activeIndex + 1, totalSlides)) / \(totalSlides)")
                            .font(.system(size: 13, weight: .semibold, design: .rounded))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 6)
                            .background(Capsule().fill(Color.white.opacity(0.16)))
                            .padding(.leading, 16)
                    } else {
                        Spacer().frame(width: 44)
                    }

                    Spacer()

                    Button {
                        dismiss()
                    } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 15, weight: .bold))
                            .foregroundStyle(.white)
                            .frame(width: 36, height: 36)
                            .background(Circle().fill(Color.white.opacity(0.18)))
                            .frame(width: 44, height: 44)
                            .contentShape(Rectangle())
                            .padding(.trailing, 14)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("关闭大图预览")
                    .accessibilityIdentifier("lightbox_close_btn")
                }
                .padding(.top, 8)
            }
            .onChange(of: activeIndex) { _ in
                resetZoom()
            }
        }
    }

    @ViewBuilder
    private func zoomableCanvas(index: Int, viewport: CGSize) -> some View {
        let remoteURL = galleryURLs.indices.contains(index) ? galleryURLs[index] : nil
        ProjectHeroShowcaseCanvas(
            project: project,
            slideIndex: index,
            remoteImageURL: remoteURL
        )
        .aspectRatio(16.0 / 10.5, contentMode: .fit)
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .padding(.horizontal, 12)
        .scaleEffect(scale)
        .offset(offset)
        .gesture(
            MagnificationGesture()
                .onChanged { val in
                    let nextScale = min(4.0, max(1.0, baseScale * val))
                    scale = nextScale
                    offset = clampedOffset(offset, for: nextScale, viewport: viewport)
                }
                .onEnded { _ in
                    baseScale = scale
                    offset = clampedOffset(offset, for: scale, viewport: viewport)
                    baseOffset = offset
                    if scale <= 1.02 {
                        withAnimation(.spring(response: 0.25)) {
                            resetZoom()
                        }
                    }
                }
        )
        .simultaneousGesture(
            DragGesture()
                .onChanged { val in
                    guard scale > 1.02 else { return }
                    let raw = CGSize(
                        width: baseOffset.width + val.translation.width,
                        height: baseOffset.height + val.translation.height
                    )
                    offset = clampedOffset(raw, for: scale, viewport: viewport)
                }
                .onEnded { _ in
                    baseOffset = offset
                }
        )
        .onTapGesture(count: 2) {
            GBHaptics.selection()
            withAnimation(.spring(response: 0.28, dampingFraction: 0.82)) {
                if scale > 1.2 {
                    resetZoom()
                } else {
                    scale = 2.4
                    baseScale = 2.4
                }
            }
        }
    }
}

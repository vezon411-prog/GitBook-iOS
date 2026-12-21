import SwiftUI

/// Full-Screen Pinch-to-Zoom & Double-Tap Screenshot Lightbox ("放大项目截图")
struct ScreenshotLightboxView: View {
    let project: RepoProject
    let slideIndex: Int
    @Environment(\.dismiss) private var dismiss

    @State private var scale: CGFloat = 1.0
    @State private var baseScale: CGFloat = 1.0
    @State private var offset: CGSize = .zero
    @State private var baseOffset: CGSize = .zero

    private func clampedOffset(_ candidate: CGSize, for currentScale: CGFloat, viewport: CGSize) -> CGSize {
        guard currentScale > 1.01 else { return .zero }
        let maxX = max(0, (viewport.width * (currentScale - 1.0)) * 0.5)
        let maxY = max(0, (viewport.height * 0.65 * (currentScale - 1.0)) * 0.5)
        return CGSize(
            width: min(maxX, max(-maxX, candidate.width)),
            height: min(maxY, max(-maxY, candidate.height))
        )
    }

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .topTrailing) {
                Color.black.ignoresSafeArea()

                VStack(spacing: 18) {
                    Spacer()

                    ProjectHeroShowcaseCanvas(project: project, slideIndex: slideIndex)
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
                                    offset = clampedOffset(offset, for: nextScale, viewport: geo.size)
                                }
                                .onEnded { _ in
                                    baseScale = scale
                                    offset = clampedOffset(offset, for: scale, viewport: geo.size)
                                    baseOffset = offset
                                    if scale <= 1.02 {
                                        withAnimation(.spring(response: 0.25)) {
                                            scale = 1.0
                                            baseScale = 1.0
                                            offset = .zero
                                            baseOffset = .zero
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
                                    offset = clampedOffset(raw, for: scale, viewport: geo.size)
                                }
                                .onEnded { _ in
                                    baseOffset = offset
                                }
                        )
                        .onTapGesture(count: 2) {
                            GBHaptics.selection()
                            withAnimation(.spring(response: 0.28, dampingFraction: 0.82)) {
                                if scale > 1.2 {
                                    scale = 1.0
                                    baseScale = 1.0
                                    offset = .zero
                                    baseOffset = .zero
                                } else {
                                    scale = 2.4
                                    baseScale = 2.4
                                }
                            }
                        }

                    if let slide = project.screenshots.indices.contains(slideIndex) ? project.screenshots[slideIndex] : nil {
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
                        Text("双指捏合或双击可放大查看细节")
                            .font(.system(size: 12.5))
                            .foregroundStyle(.white.opacity(0.65))
                    }

                    Spacer()
                }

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
                        .padding(.top, 8)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("关闭大图预览")
                .accessibilityIdentifier("lightbox_close_btn")
            }
        }
    }
}

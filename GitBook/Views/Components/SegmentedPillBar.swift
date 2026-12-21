import SwiftUI

/// Exact rounded pill segmented bar matching `收藏夹` (3 tabs), `热榜` (5 tabs), and `仓库直达` (3 tabs).
struct SegmentedPillBar<Item: Identifiable & Equatable>: View {
    let items: [Item]
    @Binding var selection: Item
    let titleProvider: (Item) -> String

    var body: some View {
        HStack(spacing: 4) {
            ForEach(items) { item in
                let isSelected = (item == selection)
                Button {
                    guard selection != item else { return }
                    GBHaptics.selection()
                    withAnimation(.spring(response: 0.26, dampingFraction: 0.82)) {
                        selection = item
                    }
                } label: {
                    Text(titleProvider(item))
                        .font(.system(size: 13.5, weight: isSelected ? .semibold : .regular))
                        .foregroundStyle(isSelected ? GBTheme.primaryText : GBTheme.secondaryText)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                        .frame(maxWidth: .infinity)
                        .frame(height: 32)
                        .background {
                            if isSelected {
                                Capsule()
                                    .fill(GBTheme.activePillSurface)
                                    .shadow(color: .black.opacity(0.07), radius: 3, x: 0, y: 1)
                            }
                        }
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(titleProvider(item))
                .accessibilityIdentifier("seg_pill_\(titleProvider(item))")
                .accessibilityAddTraits(isSelected ? [.isSelected] : [])
            }
        }
        .padding(3.5)
        .background(Capsule().fill(GBTheme.pillTrack))
    }
}

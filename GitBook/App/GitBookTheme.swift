import SwiftUI
import UIKit

// MARK: - Design System Tokens (1:1 Match with GitBook Promo Video)

enum GBTheme {
    /// Signature Xiaohongshu / GitBook Coral Red (#E53948 light / #FF4757 dark)
    static let brandRed = Color(UIColor { trait in
        trait.userInterfaceStyle == .dark
            ? UIColor(red: 1.00, green: 0.28, blue: 0.35, alpha: 1.0)
            : UIColor(red: 0.90, green: 0.22, blue: 0.28, alpha: 1.0)
    })

    /// Hashtag / Topic Link Blue (#2F6FDB)
    static let topicBlue = Color(UIColor { trait in
        trait.userInterfaceStyle == .dark
            ? UIColor(red: 0.42, green: 0.67, blue: 0.98, alpha: 1.0)
            : UIColor(red: 0.19, green: 0.44, blue: 0.84, alpha: 1.0)
    })

    /// macOS / iOS Source Folder Sky Blue (#3C9BFF)
    static let folderSkyBlue = Color(red: 0.235, green: 0.608, blue: 1.0)

    /// Waterfall Canvas Background (#F6F7F9 light / #0E1014 dark)
    static let canvasBackground = Color(UIColor { trait in
        trait.userInterfaceStyle == .dark
            ? UIColor(red: 0.055, green: 0.063, blue: 0.078, alpha: 1.0)
            : UIColor(red: 0.965, green: 0.969, blue: 0.976, alpha: 1.0)
    })

    /// Card & Primary Navigation Surface (#FFFFFF light / #171920 dark)
    static let cardSurface = Color(UIColor { trait in
        trait.userInterfaceStyle == .dark
            ? UIColor(red: 0.090, green: 0.098, blue: 0.125, alpha: 1.0)
            : UIColor.white
    })

    /// Pill Switcher Track & Search Input Surface (#F1F2F5 light / #232631 dark)
    static let pillTrack = Color(UIColor { trait in
        trait.userInterfaceStyle == .dark
            ? UIColor(red: 0.137, green: 0.149, blue: 0.192, alpha: 1.0)
            : UIColor(red: 0.945, green: 0.949, blue: 0.961, alpha: 1.0)
    })

    /// Active Pill Capsule Surface (#FFFFFF light / #303443 dark)
    static let activePillSurface = Color(UIColor { trait in
        trait.userInterfaceStyle == .dark
            ? UIColor(red: 0.188, green: 0.204, blue: 0.263, alpha: 1.0)
            : UIColor.white
    })

    /// Hairline Border (#EAECEF light / #262A36 dark)
    static let hairline = Color(UIColor { trait in
        trait.userInterfaceStyle == .dark
            ? UIColor(white: 1.0, alpha: 0.09)
            : UIColor(white: 0.0, alpha: 0.06)
    })

    static let primaryText = Color(.label)
    static let secondaryText = Color(.secondaryLabel)
    static let tertiaryText = Color(.tertiaryLabel)

    static func configureSystemBarsOnce() {
        struct Once {
            static var didConfigure = false
        }
        guard !Once.didConfigure else { return }
        Once.didConfigure = true

        let navAppearance = UINavigationBarAppearance()
        navAppearance.configureWithDefaultBackground()
        UINavigationBar.appearance().standardAppearance = navAppearance
        UINavigationBar.appearance().scrollEdgeAppearance = navAppearance
    }
}

// MARK: - Cached Thread-Safe Formatters (Zero Allocation in SwiftUI body)

enum GBFormatters {
    private static let lock = NSLock()
    private static let isoParser: ISO8601DateFormatter = {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return f
    }()
    private static let isoFallbackParser: ISO8601DateFormatter = {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime]
        return f
    }()
    private static let shortDateFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "zh_CN")
        f.dateFormat = "yyyy-MM-dd"
        return f
    }()

    /// Format star count like video badges: `104.6k`, `23.2k`, `8.0k`, `569.8k`, `363`
    static func formatStars(_ count: Int) -> String {
        if count >= 1_000 {
            let kVal = Double(count) / 1_000.0
            return String(format: "%.1fk", kVal)
        }
        return "\(max(0, count))"
    }

    /// Format file sizes exactly like video `源码` list: `25 字节`, `354 字节`, `13 kB`, `130 kB`, `2.4 MB`
    static func formatBytes(_ bytes: Int) -> String {
        let safe = max(0, bytes)
        if safe < 1_000 {
            return "\(safe) 字节"
        } else if safe < 1_000_000 {
            let kb = Int(round(Double(safe) / 1_000.0))
            return "\(max(1, kb)) kB"
        } else {
            let mb = Double(safe) / 1_000_000.0
            return String(format: "%.1f MB", mb)
        }
    }

    static func formatISODate(_ isoString: String) -> String {
        lock.lock()
        defer { lock.unlock() }
        if let date = isoParser.date(from: isoString) ?? isoFallbackParser.date(from: isoString) {
            return shortDateFormatter.string(from: date)
        }
        return String(isoString.prefix(10))
    }
}

// MARK: - Subtle Native Haptics

enum GBHaptics {
    static func selection() {
        let gen = UISelectionFeedbackGenerator()
        gen.prepare()
        gen.selectionChanged()
    }

    static func impact(_ style: UIImpactFeedbackGenerator.FeedbackStyle = .light) {
        let gen = UIImpactFeedbackGenerator(style: style)
        gen.prepare()
        gen.impactOccurred()
    }

    static func success() {
        let gen = UINotificationFeedbackGenerator()
        gen.prepare()
        gen.notificationOccurred(.success)
    }
}

// MARK: - iOS 16.0+ Safe Optional Item Navigation Destination (Fixes iOS 17-only navigationDestination(item:) Trap)

private struct GBItemNavigationModifier<Item: Identifiable & Hashable, Destination: View>: ViewModifier {
    @Binding var item: Item?
    @ViewBuilder let destination: (Item) -> Destination

    @State private var lastPresentedItem: Item?

    private var isPresentedBinding: Binding<Bool> {
        Binding(
            get: { item != nil },
            set: { newValue in
                if !newValue {
                    item = nil
                }
            }
        )
    }

    func body(content: Content) -> some View {
        content
            .onChange(of: item) { newValue in
                if let newValue {
                    lastPresentedItem = newValue
                }
            }
            .navigationDestination(isPresented: isPresentedBinding) {
                if let active = item ?? lastPresentedItem {
                    destination(active)
                }
            }
    }
}

extension View {
    /// Cross-OS safe `navigationDestination` compatible with iOS 16.0, 17.0, 18.0, and 26.0+.
    func gbNavigationDestination<Item: Identifiable & Hashable, Destination: View>(
        item: Binding<Item?>,
        @ViewBuilder destination: @escaping (Item) -> Destination
    ) -> some View {
        modifier(GBItemNavigationModifier(item: item, destination: destination))
    }
}

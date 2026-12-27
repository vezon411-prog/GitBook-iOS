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
    private static let relativeFormatter: RelativeDateTimeFormatter = {
        let f = RelativeDateTimeFormatter()
        f.locale = Locale(identifier: "zh_CN")
        f.unitsStyle = .short
        return f
    }()

    /// Format star count like video badges: `104.6k`, `23.2k`, `8.0k`, `569.8k`, `363`
    static func formatStars(_ count: Int) -> String {
        if count >= 1_000_000 {
            return String(format: "%.1fm", Double(count) / 1_000_000.0)
        }
        if count >= 1_000 {
            return String(format: "%.1fk", Double(count) / 1_000.0)
        }
        return "\(max(0, count))"
    }

    /// Thousands separator without allocating a NumberFormatter: `1234567` -> `1,234,567`
    static func groupedNumber(_ value: Int) -> String {
        let digits = String(max(0, value))
        var output = ""
        for (index, character) in digits.reversed().enumerated() {
            if index > 0 && index % 3 == 0 { output.append(",") }
            output.append(character)
        }
        return String(output.reversed())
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

    private static func unsafeParse(_ isoString: String) -> Date? {
        isoParser.date(from: isoString) ?? isoFallbackParser.date(from: isoString)
    }

    static func parseISODate(_ isoString: String) -> Date? {
        guard !isoString.isEmpty else { return nil }
        lock.lock()
        defer { lock.unlock() }
        return unsafeParse(isoString)
    }

    static func formatISODate(_ isoString: String) -> String {
        lock.lock()
        defer { lock.unlock() }
        if let date = unsafeParse(isoString) {
            return shortDateFormatter.string(from: date)
        }
        return String(isoString.prefix(10))
    }

    /// `3天前`, `5小时前`
    static func relativeTime(fromISO isoString: String?) -> String? {
        guard let isoString, !isoString.isEmpty else { return nil }
        lock.lock()
        defer { lock.unlock() }
        guard let date = unsafeParse(isoString) else { return nil }
        return relativeFormatter.localizedString(for: date, relativeTo: Date())
    }
}

// MARK: - Subtle Native Haptics (Reused Main-Actor Singletons — Zero Per-Tap Allocation)

@MainActor
enum GBHaptics {
    private static let selectionGen = UISelectionFeedbackGenerator()
    private static let lightImpactGen = UIImpactFeedbackGenerator(style: .light)
    private static let mediumImpactGen = UIImpactFeedbackGenerator(style: .medium)
    private static let notificationGen = UINotificationFeedbackGenerator()

    static func selection() {
        selectionGen.selectionChanged()
    }

    static func impact(_ style: UIImpactFeedbackGenerator.FeedbackStyle = .light) {
        switch style {
        case .medium, .heavy, .rigid:
            mediumImpactGen.impactOccurred()
        default:
            lightImpactGen.impactOccurred()
        }
    }

    static func success() {
        notificationGen.notificationOccurred(.success)
    }
}

// MARK: - Process-Stable Hash (Swift `hashValue` is randomized per launch and must never drive layout)

enum GBStableHash {
    /// 64-bit FNV-1a
    static func value(_ text: String) -> UInt64 {
        var hash: UInt64 = 0xcbf29ce484222325
        for byte in text.utf8 {
            hash ^= UInt64(byte)
            hash = hash &* 0x100000001b3
        }
        return hash
    }

    static func index(_ text: String, count: Int) -> Int {
        guard count > 0 else { return 0 }
        return Int(value(text) % UInt64(count))
    }
}

/// Deterministic SplitMix64 generator so every "换一批" seed reproduces the same plan.
struct GBSeededGenerator: RandomNumberGenerator {
    private var state: UInt64

    init(seed: UInt64) {
        state = seed &+ 0x9E3779B97F4A7C15
    }

    mutating func next() -> UInt64 {
        state = state &+ 0x9E3779B97F4A7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9
        z = (z ^ (z >> 27)) &* 0x94D049BB133111EB
        return z ^ (z >> 31)
    }
}

/// GitHub search qualifiers require UTC `yyyy-MM-dd`.
enum GBDateQuery {
    private static let lock = NSLock()
    private static let formatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = TimeZone(identifier: "UTC")
        f.dateFormat = "yyyy-MM-dd"
        return f
    }()

    static func daysAgo(_ days: Int) -> String {
        let date = Date().addingTimeInterval(-Double(max(0, days)) * 86_400)
        lock.lock()
        defer { lock.unlock() }
        return formatter.string(from: date)
    }
}

enum GBTextHeuristics {
    static func containsCJK(_ text: String) -> Bool {
        text.unicodeScalars.contains { scalar in
            (0x4E00...0x9FFF).contains(scalar.value) || (0x3400...0x4DBF).contains(scalar.value)
        }
    }

    /// True when the text is predominantly Latin letters (safe to send to an en -> zh translator, including English-first bilingual descriptions).
    static func isMostlyLatin(_ text: String) -> Bool {
        var letters = 0
        var latin = 0
        for scalar in text.unicodeScalars where CharacterSet.letters.contains(scalar) {
            letters += 1
            if scalar.value < 0x250 { latin += 1 }
        }
        guard letters >= 3 else { return false }
        return Double(latin) / Double(letters) > 0.72
    }
}

/// Lightweight HTML-to-text cleanup shared by the trending scraper and README renderer.
enum GBHTMLText {
    private static let tagRegex = try? NSRegularExpression(pattern: "<[^>]+>", options: [])
    private static let whitespaceRegex = try? NSRegularExpression(pattern: "\\s+", options: [])

    static func replace(_ regex: NSRegularExpression?, in text: String, with template: String) -> String {
        guard let regex else { return text }
        let range = NSRange(location: 0, length: (text as NSString).length)
        return regex.stringByReplacingMatches(in: text, options: [], range: range, withTemplate: template)
    }

    static func stripTags(_ text: String) -> String {
        replace(tagRegex, in: text, with: " ")
    }

    static func decodeEntities(_ text: String) -> String {
        guard text.contains("&") else { return text }
        var output = text
        let table: [(String, String)] = [
            ("&nbsp;", " "), ("&lt;", "<"), ("&gt;", ">"), ("&quot;", "\""),
            ("&#39;", "'"), ("&#x27;", "'"), ("&apos;", "'"), ("&#x2F;", "/"),
            ("&mdash;", "—"), ("&ndash;", "–"), ("&hellip;", "…"), ("&copy;", "©"),
            ("&amp;", "&")
        ]
        for (entity, replacement) in table {
            output = output.replacingOccurrences(of: entity, with: replacement)
        }
        return output
    }

    static func collapseWhitespace(_ text: String) -> String {
        replace(whitespaceRegex, in: text, with: " ").trimmingCharacters(in: .whitespacesAndNewlines)
    }

    static func clean(_ text: String) -> String {
        collapseWhitespace(decodeEntities(stripTags(text)))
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

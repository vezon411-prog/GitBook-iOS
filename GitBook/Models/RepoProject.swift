import Foundation

// MARK: - Navigation & Filter Enumerations

enum AppRootTab: String, CaseIterable, Identifiable {
    case home = "首页"
    case trending = "热榜"
    case favorites = "收藏"
    case profile = "我的"

    var id: String { rawValue }
}

enum HomeTopFeedTab: String, CaseIterable, Identifiable {
    case following = "关注"
    case discover = "发现"
    case latest = "最新"

    var id: String { rawValue }
}

enum DiscoveryChannel: String, CaseIterable, Identifiable, Codable {
    case recommended = "推荐"
    case ai = "AI"
    case productivity = "效率"
    case apple = "苹果"
    case design = "设计"
    case media = "影音"
    case hardware = "硬件"
    case dev = "开发"
    case terminal = "终端"
    case selfHosted = "自托管"

    var id: String { rawValue }

    static let defaultHomeChannels: [DiscoveryChannel] = [
        .recommended, .ai, .productivity, .apple, .design, .media, .hardware, .dev
    ]

    var githubSearchQuery: String {
        switch self {
        case .recommended: return "stars:>5000"
        case .ai: return "topic:ai stars:>1500"
        case .productivity: return "topic:productivity stars:>1000"
        case .apple: return "topic:macos OR topic:swift stars:>1000"
        case .design: return "topic:design OR topic:canvas stars:>1000"
        case .media: return "topic:video OR topic:audio stars:>1000"
        case .hardware: return "topic:embedded OR topic:firmware stars:>1000"
        case .dev: return "topic:developer-tools stars:>2000"
        case .terminal: return "topic:terminal OR topic:cli stars:>1000"
        case .selfHosted: return "topic:self-hosted stars:>1500"
        }
    }
}

enum TrendingPeriod: String, CaseIterable, Identifiable {
    case allTime = "总榜"
    case oneDay = "1 天"
    case threeDays = "3 天"
    case sevenDays = "7 天"
    case latest = "最新"

    var id: String { rawValue }
}

enum CollectionBucket: String, CaseIterable, Identifiable {
    case bookmarked = "收藏"
    case liked = "喜欢"
    case githubStar = "GitHub Star"

    var id: String { rawValue }
}

enum RepoWorkspaceTab: String, CaseIterable, Identifiable {
    case readme = "README"
    case source = "源码"
    case activity = "动态"

    var id: String { rawValue }
}

enum AppearancePreference: String, CaseIterable, Identifiable, Codable {
    case system = "跟随系统"
    case light = "浅色模式"
    case dark = "深色模式"

    var id: String { rawValue }
}

// MARK: - Visual Poster Style (Matching Video Card Covers)

enum PosterVisualPreset: String, Codable, Equatable {
    case mochiAnimeSunset
    case localSendMintRadar
    case codeEditPurpleIDE
    case excalidrawSketchFlow
    case buildYourOwnXPeach
    case awesomeDogLavender
    case reaMintLilac
    case publicApisSkyLavender
    case freeBooksPeach
    case freeCodeCampRose
    case dynamicPastel
}

// MARK: - Repository Source Tree, Commits & Comments

struct RepoFileNode: Identifiable, Codable, Equatable, Hashable {
    var id: String { path }
    let name: String
    let path: String
    let isDirectory: Bool
    let sizeBytes: Int
    let downloadURL: String?
    let inlineContent: String?
    let children: [RepoFileNode]?

    init(
        name: String,
        path: String,
        isDirectory: Bool,
        sizeBytes: Int = 0,
        downloadURL: String? = nil,
        inlineContent: String? = nil,
        children: [RepoFileNode]? = nil
    ) {
        self.name = name
        self.path = path
        self.isDirectory = isDirectory
        self.sizeBytes = sizeBytes
        self.downloadURL = downloadURL
        self.inlineContent = inlineContent
        self.children = children
    }
}

struct RepoCommitEvent: Identifiable, Codable, Equatable, Hashable {
    let id: String
    let shaShort: String
    let message: String
    let author: String
    let dateText: String
    let tagBadge: String?
}

struct DiscussionComment: Identifiable, Codable, Equatable, Hashable {
    let id: String
    let author: String
    let avatarSymbol: String
    let content: String
    let dateText: String
    var likes: Int
}

struct ProjectScreenshotSlide: Identifiable, Codable, Equatable, Hashable {
    let id: String
    let title: String
    let caption: String
    let imageURL: String?
    let showcaseKind: String
}

// MARK: - Core Open-Source Project Model

struct RepoProject: Identifiable, Codable, Equatable, Hashable {
    /// Canonical lowercase `"owner/name"` identifier for stable SwiftUI identity & deduplication
    var id: String { "\(owner.lowercased())/\(name.lowercased())" }

    let owner: String
    let name: String
    var chineseHeadline: String
    var chineseEditorial: String
    var englishDescription: String
    var stars: Int
    var starsDelta1d: Int
    var starsDelta3d: Int
    var starsDelta7d: Int
    var forks: Int
    var language: String
    var license: String
    var defaultBranch: String
    var hashtags: [String]
    var channels: [DiscoveryChannel]
    var posterPreset: PosterVisualPreset
    /// Height-to-width ratio of cover image on waterfall card (e.g. 0.85 .. 1.25 for Xiaohongshu staggered masonry)
    var coverHeightRatio: Double
    var ownerAvatarURL: String?
    var openGraphImageURL: String?
    var screenshots: [ProjectScreenshotSlide]
    var seedRootFiles: [RepoFileNode]
    var seedTotalRootCount: Int?
    var seedReadmeMarkdown: String
    var seedCommits: [RepoCommitEvent]
    var seedComments: [DiscussionComment]
    var updatedAtISO: String
    var isLiveFetched: Bool

    var fullName: String { "\(owner)/\(name)" }
    var githubWebURL: String {
        let safeOwner = owner.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed.subtracting(CharacterSet(charactersIn: "/"))) ?? owner
        let safeName = name.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed.subtracting(CharacterSet(charactersIn: "/"))) ?? name
        return "https://github.com/\(safeOwner)/\(safeName)"
    }
    var formattedStars: String { GBFormatters.formatStars(stars) }
}

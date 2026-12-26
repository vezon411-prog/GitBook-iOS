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

    /// GitHub topics that back each channel's live, infinitely paginated feed.
    var topicPool: [String] {
        switch self {
        case .recommended:
            return []
        case .ai:
            return ["llm", "ai-agent", "machine-learning", "stable-diffusion", "rag", "chatgpt", "deep-learning", "generative-ai", "mcp", "local-llm"]
        case .productivity:
            return ["productivity", "note-taking", "markdown", "obsidian", "automation", "launcher", "clipboard", "pdf", "knowledge-base"]
        case .apple:
            return ["macos", "swiftui", "ios", "swift", "menubar", "macos-app", "apple-silicon", "xcode"]
        case .design:
            return ["design", "design-system", "ui-components", "icons", "figma", "svg", "animation", "whiteboard"]
        case .media:
            return ["video", "audio", "music", "media-player", "ffmpeg", "downloader", "podcast", "streaming"]
        case .hardware:
            return ["esp32", "arduino", "embedded", "raspberry-pi", "firmware", "3d-printing", "iot", "mechanical-keyboard"]
        case .dev:
            return ["developer-tools", "devtools", "database", "api", "testing", "vscode-extension", "git", "compiler"]
        case .terminal:
            return ["terminal", "cli", "tui", "shell", "neovim", "zsh", "command-line"]
        case .selfHosted:
            return ["self-hosted", "homelab", "docker", "nas", "home-assistant", "media-server"]
        }
    }

    static var allTopicPool: [String] {
        allCases.flatMap { $0.topicPool }
    }
}

enum TrendingPeriod: String, CaseIterable, Identifiable {
    case allTime = "总榜"
    case oneDay = "1 天"
    case threeDays = "3 天"
    case sevenDays = "7 天"
    case latest = "最新"

    var id: String { rawValue }

    /// Prefix of the real "stars gained" badge scraped from github.com/trending.
    var trendBadgePrefix: String? {
        switch self {
        case .oneDay: return "今日"
        case .sevenDays: return "本周"
        default: return nil
        }
    }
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

enum SearchSort: String, CaseIterable, Identifiable, Hashable {
    case bestMatch = "最佳匹配"
    case stars = "最多 Star"
    case updated = "最近更新"

    var id: String { rawValue }

    var apiValue: String? {
        switch self {
        case .bestMatch: return nil
        case .stars: return "stars"
        case .updated: return "updated"
        }
    }
}

enum GBLanguageCatalog {
    static let common: [String] = [
        "Swift", "Python", "TypeScript", "JavaScript", "Go", "Rust", "C++", "C",
        "Java", "Kotlin", "Dart", "C#", "Ruby", "PHP", "Shell", "Lua", "Zig", "Vue"
    ]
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
    // v1.1 live-data fields (optional so previously persisted payloads keep decoding)
    var starsTodayText: String? = nil
    var homepageURL: String? = nil
    var openIssuesCount: Int? = nil
    var pushedAtISO: String? = nil

    var fullName: String { "\(owner)/\(name)" }
    var githubWebURL: String {
        let segmentAllowed = CharacterSet.urlPathAllowed.subtracting(CharacterSet(charactersIn: "/"))
        let safeOwner = owner.addingPercentEncoding(withAllowedCharacters: segmentAllowed) ?? owner
        let safeName = name.addingPercentEncoding(withAllowedCharacters: segmentAllowed) ?? name
        return "https://github.com/\(safeOwner)/\(safeName)"
    }
    var formattedStars: String { GBFormatters.formatStars(stars) }

    /// True for curated/native Chinese headlines (not English-first bilingual descriptions with a trailing Chinese tagline).
    var hasChineseEditorial: Bool {
        GBTextHeuristics.containsCJK(chineseHeadline) && !GBTextHeuristics.isMostlyLatin(chineseHeadline)
    }

    var defaultBranchLabel: String {
        (defaultBranch.isEmpty || defaultBranch == "HEAD") ? "默认分支" : defaultBranch
    }
}

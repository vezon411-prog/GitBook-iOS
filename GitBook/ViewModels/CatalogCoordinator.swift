import Foundation
import Combine

// MARK: - Live Feed Execution Plan & State

enum FeedSourceStep: Equatable, Sendable {
    case trending(since: TrendingSince, language: String?)
    case search(query: String, sort: String?, perPage: Int, maxPages: Int)
}

struct FeedState: Equatable {
    var itemIDs: [String] = []
    var isLoading: Bool = false
    var isRefreshing: Bool = false
    var isLoadingMore: Bool = false
    var hasMore: Bool = true
    var errorMessage: String?
    var statusNotice: String?
    var seed: UInt64 = 1
    var planIndex: Int = 0
    var nextPage: Int = 1
    var hasLoadedLive: Bool = false
    var hasHydratedCache: Bool = false
    var lastUpdatedAt: Date?
}

struct LiveSearchResult {
    let items: [RepoProject]
    let totalCount: Int
    let hasMore: Bool
}

/// Pure deterministic query planner powering Xiaohongshu-style endless scrolling & fresh "换一批" rotations.
enum FeedPlanBuilder {
    static func languageQualifier(_ language: String?) -> String {
        guard let language, !language.isEmpty, language != "全部" else { return "" }
        let safe = language.replacingOccurrences(of: "\"", with: "")
        return " language:\"\(safe)\""
    }

    static func discoverPlan(channel: DiscoveryChannel, language: String?, seed: UInt64) -> [FeedSourceStep] {
        let lang = (language == nil || language == "全部") ? nil : language
        let langQ = languageQualifier(lang)
        let d7 = GBDateQuery.daysAgo(7)
        let d14 = GBDateQuery.daysAgo(14)
        let d30 = GBDateQuery.daysAgo(30)
        let d45 = GBDateQuery.daysAgo(45)
        let d90 = GBDateQuery.daysAgo(90)
        let d180 = GBDateQuery.daysAgo(180)
        let d365 = GBDateQuery.daysAgo(365)
        let starFloor = lang == nil ? 100 : 20

        if channel == .recommended {
            let d60 = GBDateQuery.daysAgo(60)
            // Cleanly partitioned, mutually exclusive star bands + fresh launches + zero-quota trending windows
            // Eliminate overlapping mega-star repeats (220k -> 191k -> 188k) on pull-to-refresh!
            var diverseSlots: [FeedSourceStep] = [
                .trending(since: .weekly, language: lang),
                .search(query: "stars:600..2000 pushed:>\(d30)\(langQ)", sort: "stars", perPage: 50, maxPages: 4),
                .search(query: "stars:2000..7000 pushed:>\(d45)\(langQ)", sort: "stars", perPage: 50, maxPages: 4),
                .trending(since: .monthly, language: lang),
                .search(query: "stars:150..600 pushed:>\(d30)\(langQ)", sort: "stars", perPage: 50, maxPages: 4),
                .search(query: "stars:7000..22000 pushed:>\(d60)\(langQ)", sort: "updated", perPage: 50, maxPages: 4),
                .search(query: "created:>\(d14) stars:>\(lang == nil ? 40 : 10)\(langQ)", sort: "stars", perPage: 50, maxPages: 4),
                .search(query: "stars:22000..75000 pushed:>\(d90)\(langQ)", sort: "updated", perPage: 50, maxPages: 3),
                .search(query: "created:>\(d45) stars:>\(lang == nil ? 120 : 25)\(langQ)", sort: "stars", perPage: 50, maxPages: 4),
                .search(query: "created:>\(d90) stars:250..2500\(langQ)", sort: "updated", perPage: 50, maxPages: 4)
            ]

            // Zero-API-quota trending pages across popular languages keep pull-to-refresh & endless scroll instant even under Search rate limits
            if lang == nil {
                var hotLangs = ["Swift", "Python", "TypeScript", "Rust", "Go", "JavaScript", "C++", "Java", "Kotlin"]
                var langRng = GBSeededGenerator(seed: seed &+ 0xA24BAED4963EE407)
                hotLangs.shuffle(using: &langRng)
                let sincePick: TrendingSince = (seed % 3 == 0) ? .monthly : ((seed % 2 == 0) ? .weekly : .daily)
                for l in hotLangs.prefix(6) {
                    diverseSlots.append(.trending(since: sincePick, language: l))
                }
            }

            var topics = DiscoveryChannel.allTopicPool
            var topicRng = GBSeededGenerator(seed: seed &+ 0x517CC1B727220A95)
            topics.shuffle(using: &topicRng)
            let sortMode = (seed % 2 == 0) ? "updated" : "stars"
            let pushedWindow = (seed % 2 == 0) ? d180 : d365
            let topicSteps: [FeedSourceStep] = topics.prefix(16).map { topic in
                .search(
                    query: "topic:\(topic) stars:>\(lang == nil ? 120 : 20) pushed:>\(pushedWindow)\(langQ)",
                    sort: sortMode,
                    perPage: 40,
                    maxPages: 3
                )
            }

            if seed <= 1 {
                return [.trending(since: .daily, language: lang)] + diverseSlots + topicSteps
            }

            // On every pull-to-refresh ("换一批"), deterministically rotate across mutually exclusive buckets & zero-quota trending
            var shuffleRng = GBSeededGenerator(seed: seed &+ 0x94D049BB133111EB)
            var rotatedDiverse = diverseSlots
            rotatedDiverse.shuffle(using: &shuffleRng)
            let shift = Int((seed - 1) % UInt64(max(1, rotatedDiverse.count)))
            rotatedDiverse = Array(rotatedDiverse[shift...]) + Array(rotatedDiverse[..<shift])
            var refreshed = rotatedDiverse + topicSteps + [.trending(since: .daily, language: lang)]
            if let first = refreshed.first, first == .trending(since: .daily, language: lang), refreshed.count > 1 {
                refreshed.swapAt(0, 1)
            }
            return refreshed
        }

        // Specific channel: every topic in channel.topicPool gets deeply paginated and shuffled per seed
        var topics = channel.topicPool
        if seed > 1 {
            var rng = GBSeededGenerator(seed: seed)
            topics.shuffle(using: &rng)
        }
        let sortMode: String = (seed % 2 == 0) ? "updated" : "stars"
        let recencyClause: String = {
            switch seed % 3 {
            case 0: return " pushed:>\(d90)"
            case 1: return " pushed:>\(d180)"
            default: return " created:>\(d365)"
            }
        }()

        var steps: [FeedSourceStep] = topics.map { topic in
            .search(
                query: "topic:\(topic) stars:>\(starFloor)\(recencyClause)\(langQ)",
                sort: sortMode,
                perPage: 40,
                maxPages: 4
            )
        }
        // Broad fallback slots so even niche language + channel combinations scroll deeply
        if let primaryTopic = topics.first {
            steps.append(
                .search(
                    query: "topic:\(primaryTopic) stars:>15\(langQ)",
                    sort: "stars",
                    perPage: 40,
                    maxPages: 5
                )
            )
            steps.append(
                .search(
                    query: "\(primaryTopic) pushed:>\(d7) stars:>10\(langQ)",
                    sort: "updated",
                    perPage: 40,
                    maxPages: 4
                )
            )
        }
        return steps
    }

    static func latestPlan(language: String?, seed: UInt64) -> [FeedSourceStep] {
        let lang = (language == nil || language == "全部") ? nil : language
        let langQ = languageQualifier(lang)
        let d3 = GBDateQuery.daysAgo(3)
        let d7 = GBDateQuery.daysAgo(7)
        let d14 = GBDateQuery.daysAgo(14)
        let d30 = GBDateQuery.daysAgo(30)
        let d60 = GBDateQuery.daysAgo(60)
        let minNew = lang == nil ? 20 : 5

        let base: [FeedSourceStep] = [
            .search(query: "created:>\(d14) stars:>\(minNew)\(langQ)", sort: "stars", perPage: 40, maxPages: 5),
            .search(query: "created:>\(d7) stars:>\(max(3, minNew / 2))\(langQ)", sort: "updated", perPage: 40, maxPages: 5),
            .search(query: "pushed:>\(d3) stars:>\(lang == nil ? 250 : 35)\(langQ)", sort: "updated", perPage: 40, maxPages: 5),
            .search(query: "created:>\(d30) stars:>\(lang == nil ? 60 : 12)\(langQ)", sort: "stars", perPage: 40, maxPages: 5),
            .search(query: "created:>\(d60) stars:>\(lang == nil ? 120 : 20)\(langQ)", sort: "updated", perPage: 40, maxPages: 4)
        ]
        guard seed > 1, !base.isEmpty else { return base }
        let shift = Int((seed - 1) % UInt64(base.count))
        return Array(base[shift...]) + Array(base[..<shift])
    }

    static func followingPlan(owners: [String], language: String?) -> [FeedSourceStep] {
        let cleaned = owners
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() }
            .filter { !$0.isEmpty }
            .sorted()
        guard !cleaned.isEmpty else { return [] }
        let lang = (language == nil || language == "全部") ? nil : language
        let langQ = languageQualifier(lang)

        var steps: [FeedSourceStep] = []
        var idx = 0
        while idx < cleaned.count {
            let chunk = cleaned[idx..<min(cleaned.count, idx + 6)]
            let usersClause = chunk.map { "user:\($0)" }.joined(separator: " ")
            steps.append(.search(query: "\(usersClause)\(langQ)", sort: "updated", perPage: 40, maxPages: 4))
            idx += 6
        }
        return steps
    }

    static func trendingPlan(period: TrendingPeriod, language: String?, seed: UInt64 = 1) -> [FeedSourceStep] {
        let lang = (language == nil || language == "全部") ? nil : language
        let langQ = languageQualifier(lang)
        let d2 = GBDateQuery.daysAgo(2)
        let d3 = GBDateQuery.daysAgo(3)
        let d7 = GBDateQuery.daysAgo(7)
        let d14 = GBDateQuery.daysAgo(14)
        let d30 = GBDateQuery.daysAgo(30)

        var steps: [FeedSourceStep]
        switch period {
        case .oneDay:
            steps = [
                .trending(since: .daily, language: lang),
                .search(query: "created:>\(d2) stars:>\(lang == nil ? 12 : 3)\(langQ)", sort: "stars", perPage: 40, maxPages: 4),
                .search(query: "pushed:>\(d2) stars:>\(lang == nil ? 400 : 40)\(langQ)", sort: "stars", perPage: 40, maxPages: 4),
                .trending(since: .weekly, language: lang)
            ]
        case .threeDays:
            steps = [
                .search(query: "created:>\(d3) stars:>\(lang == nil ? 15 : 4)\(langQ)", sort: "stars", perPage: 40, maxPages: 4),
                .trending(since: .daily, language: lang),
                .search(query: "created:>\(d7) stars:>\(lang == nil ? 35 : 8)\(langQ)", sort: "stars", perPage: 40, maxPages: 4),
                .search(query: "pushed:>\(d3) stars:>\(lang == nil ? 600 : 50)\(langQ)", sort: "stars", perPage: 40, maxPages: 3)
            ]
        case .sevenDays:
            steps = [
                .trending(since: .weekly, language: lang),
                .search(query: "created:>\(d7) stars:>\(lang == nil ? 35 : 8)\(langQ)", sort: "stars", perPage: 40, maxPages: 4),
                .trending(since: .monthly, language: lang),
                .search(query: "created:>\(d14) stars:>\(lang == nil ? 80 : 15)\(langQ)", sort: "stars", perPage: 40, maxPages: 4)
            ]
        case .allTime:
            let primaryFloor = lang == nil ? 20_000 : 300
            let secondaryFloor = lang == nil ? 5_000 : 50
            let deepFloor = lang == nil ? 1_000 : 15
            steps = [
                .search(query: "stars:>\(primaryFloor)\(langQ)", sort: "stars", perPage: 40, maxPages: 6),
                .search(query: "stars:\(secondaryFloor)..\(primaryFloor)\(langQ)", sort: "stars", perPage: 40, maxPages: 5),
                .search(query: "stars:\(deepFloor)..\(secondaryFloor)\(langQ)", sort: "stars", perPage: 40, maxPages: 4)
            ]
        case .latest:
            steps = [
                .search(query: "created:>\(d7) stars:>\(lang == nil ? 12 : 3)\(langQ)", sort: "stars", perPage: 40, maxPages: 5),
                .search(query: "created:>\(d14) stars:>\(lang == nil ? 25 : 5)\(langQ)", sort: "updated", perPage: 40, maxPages: 5),
                .search(query: "created:>\(d30) stars:>\(lang == nil ? 50 : 10)\(langQ)", sort: "stars", perPage: 40, maxPages: 4)
            ]
        }

        if seed > 1 && steps.count > 1 && period != .allTime {
            let shift = Int((seed - 1) % UInt64(steps.count))
            steps = Array(steps[shift...]) + Array(steps[..<shift])
        }
        return steps
    }
}

// MARK: - CatalogCoordinator

@MainActor
final class CatalogCoordinator: ObservableObject {
    @Published private(set) var projectsByID: [String: RepoProject] = [:]
    @Published private(set) var catalogOrder: [String] = []
    @Published private(set) var feeds: [String: FeedState] = [:]
    @Published var selectedLanguageFilter: String?

    private var feedEpoch: [String: UInt64] = [:]
    /// Unstructured per-feed refresh tasks immune to SwiftUI `.refreshable` gesture-release cancellation!
    private var activeRefreshTasks: [String: Task<Void, Never>] = [:]
    /// Rolling memory of recently surfaced top-of-feed repo IDs so repeated "换一批" pulls stay fresh.
    private var recentShownOrder: [String] = []
    private var recentShownSet: Set<String> = []

    init() {
        var map: [String: RepoProject] = [:]
        var order: [String] = []
        let preferredLeadOrder = [
            "localsend/localsend",
            "codeeditapp/codeedit",
            "mochidiffusion/mochidiffusion",
            "excalidraw/excalidraw"
        ]
        for item in CuratedCatalog.allProjects {
            map[item.id] = item
        }
        for lead in preferredLeadOrder where map[lead] != nil {
            order.append(lead)
        }
        for item in CuratedCatalog.allProjects where !order.contains(item.id) {
            order.append(item.id)
        }
        self.projectsByID = map
        self.catalogOrder = order

        if ProcessInfo.processInfo.arguments.contains("--uitesting-reset") {
            Task { await FeedCacheStore.shared.clearAll() }
        }
    }

    // MARK: - Feed Keys

    func homeFeedKey(topTab: HomeTopFeedTab, channel: DiscoveryChannel, followedOwners: Set<String>) -> String {
        let lang = selectedLanguageFilter ?? "all"
        switch topTab {
        case .discover:
            return "home:discover:\(channel.rawValue):\(lang)"
        case .latest:
            return "home:latest:\(lang)"
        case .following:
            let ownersSig = followedOwners.sorted().joined(separator: ",")
            return "home:following:\(ownersSig):\(lang)"
        }
    }

    func trendingFeedKey(period: TrendingPeriod) -> String {
        let lang = selectedLanguageFilter ?? "all"
        return "trending:\(period.rawValue):\(lang)"
    }

    func feedState(for key: String) -> FeedState {
        feeds[key] ?? FeedState()
    }

    // MARK: - Registry & Persistence Hydration

    func mergeCustomProjects(_ customs: [RepoProject]) {
        for proj in customs {
            projectsByID[proj.id] = proj
            if !catalogOrder.contains(proj.id) {
                catalogOrder.insert(proj.id, at: 0)
            }
        }
    }

    func project(for id: String) -> RepoProject? {
        projectsByID[id.lowercased()]
    }

    func allAvailableLanguages() -> [String] {
        var langs = GBLanguageCatalog.common
        for proj in projectsByID.values where !proj.language.isEmpty && proj.language != "其他" && proj.language != "开源" {
            if !langs.contains(where: { $0.caseInsensitiveCompare(proj.language) == .orderedSame }) {
                langs.append(proj.language)
            }
        }
        return ["全部"] + langs
    }

    func hydratePersistedProjects(from engagement: UserEngagementStore) {
        for (_, extProj) in engagement.cachedExternalProjects {
            if projectsByID[extProj.id] == nil {
                projectsByID[extProj.id] = extProj
                catalogOrder.append(extProj.id)
            }
        }
        mergeCustomProjects(engagement.customProjects)
    }

    /// Pure read-only lookup combining in-memory catalog with persisted custom/cached snapshots (zero @Published writes during body!).
    private func readMergedMapAndOrder(engagement: UserEngagementStore) -> (map: [String: RepoProject], order: [String]) {
        var map = projectsByID
        var order = catalogOrder
        for (_, ext) in engagement.cachedExternalProjects where map[ext.id] == nil {
            map[ext.id] = ext
            order.append(ext.id)
        }
        for custom in engagement.customProjects {
            map[custom.id] = custom
            if !order.contains(custom.id) {
                order.insert(custom.id, at: 0)
            }
        }
        return (map, order)
    }

    // MARK: - Pure Read-Only Feed Projections (Zero @Published Writes in View.body!)

    func projectsForHome(
        topTab: HomeTopFeedTab,
        channel: DiscoveryChannel,
        engagement: UserEngagementStore
    ) -> [RepoProject] {
        let merged = readMergedMapAndOrder(engagement: engagement)
        let key = homeFeedKey(topTab: topTab, channel: channel, followedOwners: engagement.followedOwners)
        let state = feeds[key]

        if let state, !state.itemIDs.isEmpty {
            return state.itemIDs.compactMap { merged.map[$0] }
        }

        if state == nil || state?.isLoading == true {
            return []
        }

        return offlineFallbackForHome(topTab: topTab, channel: channel, engagement: engagement, merged: merged)
    }

    func projectsForTrending(period: TrendingPeriod) -> [RepoProject] {
        let key = trendingFeedKey(period: period)
        let state = feeds[key]
        if let state, !state.itemIDs.isEmpty {
            return state.itemIDs.compactMap { projectsByID[$0] }
        }
        if state == nil || state?.isLoading == true {
            return []
        }
        return offlineFallbackForTrending(period: period)
    }

    func projectsForCollection(bucket: CollectionBucket, engagement: UserEngagementStore) -> [RepoProject] {
        let merged = readMergedMapAndOrder(engagement: engagement)
        let targetIDs: Set<String>
        switch bucket {
        case .bookmarked:
            targetIDs = engagement.bookmarkedIDs
        case .liked:
            targetIDs = engagement.likedIDs
        case .githubStar:
            targetIDs = engagement.githubStarredIDs
        }

        let preferred = [
            "localsend/localsend",
            "codeeditapp/codeedit",
            "mochidiffusion/mochidiffusion",
            "excalidraw/excalidraw"
        ]
        let matched = targetIDs.compactMap { merged.map[$0] }
        return matched.sorted { lhs, rhs in
            let li = preferred.firstIndex(of: lhs.id) ?? 999
            let ri = preferred.firstIndex(of: rhs.id) ?? 999
            if li != ri { return li < ri }
            return lhs.stars > rhs.stars
        }
    }

    func localSearch(query: String, language: String? = nil) -> [RepoProject] {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let activeLang = (language == nil || language == "全部") ? nil : language
        return catalogOrder.compactMap { projectsByID[$0] }.filter { proj in
            if let activeLang, proj.language.caseInsensitiveCompare(activeLang) != .orderedSame {
                return false
            }
            guard !q.isEmpty else { return true }
            return proj.name.lowercased().contains(q)
                || proj.owner.lowercased().contains(q)
                || proj.fullName.lowercased().contains(q)
                || proj.chineseHeadline.lowercased().contains(q)
                || proj.chineseEditorial.lowercased().contains(q)
                || proj.englishDescription.lowercased().contains(q)
                || proj.language.lowercased().contains(q)
                || proj.hashtags.contains(where: { $0.lowercased().contains(q) })
        }
    }

    private func offlineFallbackForHome(
        topTab: HomeTopFeedTab,
        channel: DiscoveryChannel,
        engagement: UserEngagementStore,
        merged: (map: [String: RepoProject], order: [String])
    ) -> [RepoProject] {
        var base = merged.order.compactMap { merged.map[$0] }
        if let lang = selectedLanguageFilter, lang != "全部" {
            base = base.filter { $0.language.caseInsensitiveCompare(lang) == .orderedSame }
        }
        switch topTab {
        case .following:
            return base.filter { engagement.followedOwners.contains($0.owner.lowercased()) }
        case .latest:
            return base.sorted { $0.updatedAtISO > $1.updatedAtISO }
        case .discover:
            if channel == .recommended { return base }
            return base.filter {
                $0.channels.contains(channel)
                    || $0.hashtags.contains(where: { $0.caseInsensitiveCompare(channel.rawValue) == .orderedSame })
            }
        }
    }

    private func offlineFallbackForTrending(period: TrendingPeriod) -> [RepoProject] {
        var base = catalogOrder.compactMap { projectsByID[$0] }
        if let lang = selectedLanguageFilter, lang != "全部" {
            base = base.filter { $0.language.caseInsensitiveCompare(lang) == .orderedSame }
        }
        switch period {
        case .allTime:
            return base.sorted { $0.stars > $1.stars }
        case .oneDay:
            return base.sorted { $0.starsDelta1d > $1.starsDelta1d }
        case .threeDays:
            return base.sorted { $0.starsDelta3d > $1.starsDelta3d }
        case .sevenDays:
            return base.sorted { $0.starsDelta7d > $1.starsDelta7d }
        case .latest:
            return base.sorted { $0.updatedAtISO > $1.updatedAtISO }
        }
    }

    // MARK: - Live Feed Lifecycle (Initial Load, Pull-Down "换一批", Endless Scroll-Down Auto-Refresh)

    func loadHomeIfNeeded(topTab: HomeTopFeedTab, channel: DiscoveryChannel, engagement: UserEngagementStore) async {
        let key = homeFeedKey(topTab: topTab, channel: channel, followedOwners: engagement.followedOwners)
        if topTab == .following && engagement.followedOwners.isEmpty {
            var state = feeds[key] ?? FeedState()
            state.itemIDs = []
            state.isLoading = false
            state.hasMore = false
            state.errorMessage = nil
            state.hasLoadedLive = true
            feeds[key] = state
            return
        }
        let owners = Array(engagement.followedOwners)
        let extraChannel: DiscoveryChannel? = (topTab == .discover) ? channel : nil
        await ensureLoaded(key: key, extraChannel: extraChannel, endless: topTab != .following) { seed in
            self.homePlan(topTab: topTab, channel: channel, followedOwners: owners, seed: seed)
        }
    }

    func refreshHome(topTab: HomeTopFeedTab, channel: DiscoveryChannel, engagement: UserEngagementStore) async {
        let key = homeFeedKey(topTab: topTab, channel: channel, followedOwners: engagement.followedOwners)
        if topTab == .following && engagement.followedOwners.isEmpty {
            return
        }
        let owners = Array(engagement.followedOwners)
        let extraChannel: DiscoveryChannel? = (topTab == .discover) ? channel : nil
        let rotateSeed = (topTab != .following)
        await runDetachedRefresh(key: key) {
            await self.performRefresh(key: key, rotateSeed: rotateSeed, extraChannel: extraChannel, endless: topTab != .following) { seed in
                self.homePlan(topTab: topTab, channel: channel, followedOwners: owners, seed: seed)
            }
        }
    }

    func loadMoreHome(topTab: HomeTopFeedTab, channel: DiscoveryChannel, engagement: UserEngagementStore) async {
        let key = homeFeedKey(topTab: topTab, channel: channel, followedOwners: engagement.followedOwners)
        let owners = Array(engagement.followedOwners)
        let extraChannel: DiscoveryChannel? = (topTab == .discover) ? channel : nil
        await performLoadMore(key: key, extraChannel: extraChannel, endless: topTab != .following) { seed in
            self.homePlan(topTab: topTab, channel: channel, followedOwners: owners, seed: seed)
        }
    }

    func loadTrendingIfNeeded(period: TrendingPeriod) async {
        let key = trendingFeedKey(period: period)
        let lang = selectedLanguageFilter
        await ensureLoaded(key: key, extraChannel: nil, endless: true) { seed in
            FeedPlanBuilder.trendingPlan(period: period, language: lang, seed: seed)
        }
    }

    func refreshTrending(period: TrendingPeriod) async {
        let key = trendingFeedKey(period: period)
        let lang = selectedLanguageFilter
        await runDetachedRefresh(key: key) {
            await self.performRefresh(key: key, rotateSeed: period != .allTime, extraChannel: nil, endless: true) { seed in
                FeedPlanBuilder.trendingPlan(period: period, language: lang, seed: seed)
            }
        }
    }

    private func runDetachedRefresh(key: String, work: @escaping @MainActor () async -> Void) async {
        if let existing = activeRefreshTasks[key] {
            await existing.value
            return
        }
        let task = Task { @MainActor [weak self] in
            defer { self?.activeRefreshTasks[key] = nil }
            await work()
        }
        activeRefreshTasks[key] = task
        await task.value
    }

    func loadMoreTrending(period: TrendingPeriod) async {
        let key = trendingFeedKey(period: period)
        let lang = selectedLanguageFilter
        await performLoadMore(key: key, extraChannel: nil, endless: true) { seed in
            FeedPlanBuilder.trendingPlan(period: period, language: lang, seed: seed)
        }
    }

    private func homePlan(
        topTab: HomeTopFeedTab,
        channel: DiscoveryChannel,
        followedOwners: [String],
        seed: UInt64
    ) -> [FeedSourceStep] {
        switch topTab {
        case .discover:
            return FeedPlanBuilder.discoverPlan(channel: channel, language: selectedLanguageFilter, seed: seed)
        case .latest:
            return FeedPlanBuilder.latestPlan(language: selectedLanguageFilter, seed: seed)
        case .following:
            return FeedPlanBuilder.followingPlan(owners: followedOwners, language: selectedLanguageFilter)
        }
    }

    // MARK: - Core Endless Paginated Engine

    private func recordRecentlyShown(_ ids: [String]) {
        for id in ids.prefix(18) {
            if recentShownSet.insert(id).inserted {
                recentShownOrder.append(id)
            }
        }
        if recentShownOrder.count > 180 {
            let overflow = recentShownOrder.count - 180
            let evicted = recentShownOrder.prefix(overflow)
            recentShownOrder.removeFirst(overflow)
            for id in evicted {
                recentShownSet.remove(id)
            }
        }
    }

    private func ensureLoaded(
        key: String,
        extraChannel: DiscoveryChannel?,
        endless: Bool,
        planBuilder: @escaping (UInt64) -> [FeedSourceStep]
    ) async {
        var state = feeds[key] ?? FeedState()

        if !state.hasHydratedCache {
            state.hasHydratedCache = true
            if let snapshot = await FeedCacheStore.shared.load(key), !snapshot.items.isEmpty {
                absorbLiveRepositories(snapshot.items, extraChannel: extraChannel)
                state.itemIDs = snapshot.items.map(\.id)
                state.seed = snapshot.seed
                state.planIndex = snapshot.planIndex
                state.nextPage = snapshot.nextPage
                state.hasMore = endless ? true : snapshot.hasMore
                state.lastUpdatedAt = snapshot.savedAt
            }
            feeds[key] = state
        }

        if state.hasLoadedLive && !state.itemIDs.isEmpty {
            return
        }
        if state.isLoading || state.isRefreshing {
            return
        }

        state.isLoading = true
        state.errorMessage = nil
        feeds[key] = state
        let epoch = (feedEpoch[key] ?? 0) &+ 1
        feedEpoch[key] = epoch

        await fetchNextAvailableBatch(
            key: key,
            epoch: epoch,
            seed: state.seed,
            planBuilder: planBuilder,
            startingPlanIndex: 0,
            startingPage: 1,
            replaceExisting: true,
            avoidLeadingIDs: [],
            extraChannel: extraChannel,
            isRefresh: false,
            endless: endless
        )
    }

    private func performRefresh(
        key: String,
        rotateSeed: Bool,
        extraChannel: DiscoveryChannel?,
        endless: Bool,
        planBuilder: @escaping (UInt64) -> [FeedSourceStep]
    ) async {
        let epoch = (feedEpoch[key] ?? 0) &+ 1
        feedEpoch[key] = epoch

        var state = feeds[key] ?? FeedState()
        let previousTopIDs = Set(state.itemIDs.prefix(24)).union(recentShownSet)
        if rotateSeed {
            state.seed = state.seed &+ 1
        }
        state.isRefreshing = true
        state.errorMessage = nil
        state.statusNotice = nil
        feeds[key] = state

        await fetchNextAvailableBatch(
            key: key,
            epoch: epoch,
            seed: state.seed,
            planBuilder: planBuilder,
            startingPlanIndex: 0,
            startingPage: 1,
            replaceExisting: true,
            avoidLeadingIDs: rotateSeed ? previousTopIDs : [],
            extraChannel: extraChannel,
            isRefresh: true,
            endless: endless
        )
    }

    private func performLoadMore(
        key: String,
        extraChannel: DiscoveryChannel?,
        endless: Bool,
        planBuilder: @escaping (UInt64) -> [FeedSourceStep]
    ) async {
        var state = feeds[key] ?? FeedState()
        guard !state.isLoading, !state.isRefreshing, !state.isLoadingMore else { return }
        guard state.hasMore || endless else { return }

        let epoch = feedEpoch[key] ?? 0
        state.isLoadingMore = true
        state.errorMessage = nil
        feeds[key] = state

        var currentSeed = state.seed
        var startPlanIdx = state.planIndex
        var startPage = state.nextPage

        // Endless Xiaohongshu rollover: when a plan reaches its tail, spin up a brand-new seed automatically!
        let currentPlan = planBuilder(currentSeed)
        if endless && startPlanIdx >= currentPlan.count {
            currentSeed = currentSeed &+ 1
            startPlanIdx = 0
            startPage = 1
        }

        await fetchNextAvailableBatch(
            key: key,
            epoch: epoch,
            seed: currentSeed,
            planBuilder: planBuilder,
            startingPlanIndex: startPlanIdx,
            startingPage: startPage,
            replaceExisting: false,
            avoidLeadingIDs: [],
            extraChannel: extraChannel,
            isRefresh: false,
            endless: endless
        )
    }

    private func fetchNextAvailableBatch(
        key: String,
        epoch: UInt64,
        seed initialSeed: UInt64,
        planBuilder: @escaping (UInt64) -> [FeedSourceStep],
        startingPlanIndex: Int,
        startingPage: Int,
        replaceExisting: Bool,
        avoidLeadingIDs: Set<String>,
        extraChannel: DiscoveryChannel?,
        isRefresh: Bool,
        endless: Bool
    ) async {
        var activeSeed = initialSeed
        var plan = planBuilder(activeSeed)
        guard !plan.isEmpty else {
            guard (feedEpoch[key] ?? 0) == epoch else { return }
            var state = feeds[key] ?? FeedState()
            state.isLoading = false
            state.isRefreshing = false
            state.isLoadingMore = false
            state.hasMore = false
            state.hasLoadedLive = true
            feeds[key] = state
            return
        }

        let existingIDs = replaceExisting ? Set<String>() : Set(feeds[key]?.itemIDs ?? [])
        var planIdx = startingPlanIndex
        var page = startingPage
        var lastError: Error?
        var collected: [RepoProject] = []
        var attempts = 0
        let maxAttempts = 6

        while attempts < maxAttempts {
            if Task.isCancelled || (feedEpoch[key] ?? 0) != epoch { return }
            if planIdx >= plan.count {
                if endless {
                    activeSeed = activeSeed &+ 1
                    plan = planBuilder(activeSeed)
                    planIdx = 0
                    page = 1
                    if plan.isEmpty { break }
                } else {
                    break
                }
            }

            attempts += 1
            let step = plan[planIdx]

            do {
                switch step {
                case .trending(let since, let lang):
                    let scraped = try await GitHubTrendingScraper.fetch(since: since, language: lang)
                    collected = scraped
                    planIdx += 1
                    page = 1

                case .search(let query, let sort, let perPage, let maxPages):
                    let result = try await GitHubAPIService.shared.searchRepositories(
                        query: query,
                        sort: sort,
                        page: page,
                        perPage: perPage
                    )
                    collected = result.items
                    let reachedEndOfStep = result.items.count < perPage || page >= maxPages || (page * perPage) >= min(result.totalCount, 900)
                    if reachedEndOfStep {
                        planIdx += 1
                        page = 1
                    } else {
                        page += 1
                    }
                }

                if !replaceExisting {
                    let netNew = collected.filter { !existingIDs.contains($0.id) }
                    if !netNew.isEmpty {
                        collected = netNew
                        break
                    }
                    collected = []
                    continue
                } else if !collected.isEmpty {
                    // During "换一批", if nearly every returned item was just seen and we still have attempts, skip forward once
                    let unseen = collected.filter { !avoidLeadingIDs.contains($0.id) }
                    if isRefresh && unseen.count < 6 && attempts < 3 {
                        collected = []
                        continue
                    }
                    break
                }
            } catch is CancellationError {
                guard (feedEpoch[key] ?? 0) == epoch else { return }
                var state = feeds[key] ?? FeedState()
                state.isLoading = false
                state.isRefreshing = false
                state.isLoadingMore = false
                feeds[key] = state
                return
            } catch {
                lastError = error
                if case .trending = step {
                    planIdx += 1
                    page = 1
                    continue
                }
                if let apiErr = error as? GitHubAPIError {
                    if apiErr.isRateLimited {
                        // Search API is cooling down: jump straight to the next ZERO-QUOTA trending step if available!
                        if let nextTrendingOffset = plan[(planIdx + 1)...].firstIndex(where: {
                            if case .trending = $0 { return true }
                            return false
                        }) {
                            planIdx = nextTrendingOffset
                            page = 1
                            continue
                        }
                        break
                    }
                    if case .httpError(let code) = apiErr, code == 422 {
                        planIdx += 1
                        page = 1
                        continue
                    }
                }
                break
            }
        }

        guard (feedEpoch[key] ?? 0) == epoch else { return }
        var state = feeds[key] ?? FeedState()
        state.isLoading = false
        state.isRefreshing = false
        state.isLoadingMore = false
        state.seed = activeSeed

        if !collected.isEmpty {
            absorbLiveRepositories(collected, extraChannel: extraChannel)

            if replaceExisting {
                var ordered: [String] = []
                var seen = Set<String>()
                var freshFirst = collected.filter { !avoidLeadingIDs.contains($0.id) }
                let repeatsLater = collected.filter { avoidLeadingIDs.contains($0.id) }
                if isRefresh && key.hasPrefix("home:discover:") && freshFirst.count > 2 {
                    var mixRng = GBSeededGenerator(seed: activeSeed &+ 0xD6E8FEB86659FD93)
                    freshFirst.shuffle(using: &mixRng)
                }
                for item in (freshFirst + repeatsLater) where seen.insert(item.id).inserted {
                    ordered.append(item.id)
                }
                state.itemIDs = ordered
                recordRecentlyShown(ordered)
                if isRefresh {
                    let freshCount = freshFirst.isEmpty ? ordered.count : freshFirst.count
                    let notice = "已为你刷新 \(freshCount) 个新鲜开源项目"
                    state.statusNotice = notice
                    Task { [weak self] in
                        try? await Task.sleep(nanoseconds: 2_600_000_000)
                        guard let self, self.feeds[key]?.statusNotice == notice else { return }
                        self.feeds[key]?.statusNotice = nil
                    }
                }
            } else {
                var seen = Set(state.itemIDs)
                for item in collected where seen.insert(item.id).inserted {
                    state.itemIDs.append(item.id)
                }
            }

            state.planIndex = planIdx
            state.nextPage = page
            state.hasMore = endless ? true : (planIdx < plan.count)
            state.hasLoadedLive = true
            state.errorMessage = nil
            state.lastUpdatedAt = Date()
            feeds[key] = state

            let cachedProjects = state.itemIDs.prefix(60).compactMap { projectsByID[$0] }
            let snapshot = FeedSnapshot(
                items: cachedProjects,
                seed: state.seed,
                planIndex: state.planIndex,
                nextPage: state.nextPage,
                hasMore: state.hasMore,
                savedAt: Date()
            )
            Task.detached(priority: .utility) {
                await FeedCacheStore.shared.save(snapshot, for: key)
            }
        } else {
            state.hasLoadedLive = true
            if isRefresh, let rotated = rotateCachedFallbackPool(
                extraChannel: extraChannel,
                currentIDs: state.itemIDs,
                avoidIDs: avoidLeadingIDs,
                seed: activeSeed
            ) {
                state.itemIDs = rotated
                recordRecentlyShown(rotated)
                state.errorMessage = nil
                let notice = "GitHub 接口短暂限流，已从本地实时项目池为你换一批"
                state.statusNotice = notice
                Task { [weak self] in
                    try? await Task.sleep(nanoseconds: 3_200_000_000)
                    guard let self, self.feeds[key]?.statusNotice == notice else { return }
                    self.feeds[key]?.statusNotice = nil
                }
            } else if let lastError {
                state.errorMessage = lastError.localizedDescription
            } else {
                state.planIndex = planIdx
                state.nextPage = page
                state.hasMore = endless ? true : (planIdx < plan.count)
            }
            feeds[key] = state
        }
    }

    /// Ensures pull-to-refresh NEVER freezes on the exact same top cards even during brief anonymous API rate limits.
    private func rotateCachedFallbackPool(
        extraChannel: DiscoveryChannel?,
        currentIDs: [String],
        avoidIDs: Set<String>,
        seed: UInt64
    ) -> [String]? {
        let lang = (selectedLanguageFilter == nil || selectedLanguageFilter == "全部") ? nil : selectedLanguageFilter
        var candidates = catalogOrder.compactMap { projectsByID[$0] }
        if let lang {
            candidates = candidates.filter { $0.language.caseInsensitiveCompare(lang) == .orderedSame }
        }
        if let extraChannel, extraChannel != .recommended {
            let channelMatches = candidates.filter {
                $0.channels.contains(extraChannel)
                    || $0.hashtags.contains(where: { $0.caseInsensitiveCompare(extraChannel.rawValue) == .orderedSame })
            }
            if channelMatches.count >= 4 {
                candidates = channelMatches
            }
        }
        guard candidates.count >= 4 else { return nil }

        let currentTop = Set(currentIDs.prefix(10))
        var fresh = candidates.filter { !currentTop.contains($0.id) && !avoidIDs.contains($0.id) }
        var secondary = candidates.filter { !currentTop.contains($0.id) && avoidIDs.contains($0.id) }
        var remainder = candidates.filter { currentTop.contains($0.id) }

        var rng = GBSeededGenerator(seed: seed &+ 0xBF58476D1CE4E5B9)
        fresh.shuffle(using: &rng)
        secondary.shuffle(using: &rng)
        remainder.shuffle(using: &rng)

        let combined = (fresh + secondary + remainder).map(\.id)
        guard combined.first != currentIDs.first else { return nil }
        return Array(combined.prefix(40))
    }

    // MARK: - Single Repo Hydration, Live Search & Star Sync

    func hydrateRepositoryIfNeeded(_ project: RepoProject) async {
        let needsHydration = project.defaultBranch.isEmpty
            || project.openIssuesCount == nil
            || project.pushedAtISO == nil
        guard needsHydration else { return }
        if let full = try? await GitHubAPIService.shared.fetchSingleRepository(owner: project.owner, repo: project.name) {
            absorbLiveRepositories([full], extraChannel: nil)
        }
    }

    func searchGitHubLive(
        query: String,
        sort: SearchSort = .bestMatch,
        language: String? = nil,
        page: Int = 1,
        perPage: Int = 30
    ) async throws -> LiveSearchResult {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            return LiveSearchResult(items: [], totalCount: 0, hasMore: false)
        }
        let fullQuery = trimmed + FeedPlanBuilder.languageQualifier(language)
        let pageResult = try await GitHubAPIService.shared.searchRepositories(
            query: fullQuery,
            sort: sort.apiValue,
            page: page,
            perPage: perPage
        )
        absorbLiveRepositories(pageResult.items, extraChannel: nil)
        let hydrated = pageResult.items.map { projectsByID[$0.id] ?? $0 }
        let hasMore = pageResult.items.count >= perPage && (page * perPage) < min(pageResult.totalCount, 900)
        return LiveSearchResult(items: hydrated, totalCount: pageResult.totalCount, hasMore: hasMore)
    }

    func syncGitHubStars(username: String?, engagement: UserEngagementStore) async throws -> Int {
        let cleanUser = username?.trimmingCharacters(in: .whitespacesAndNewlines)
        let effectiveUser = (cleanUser?.isEmpty == false) ? cleanUser : nil
        let starred = try await GitHubAPIService.shared.fetchStarredRepositories(username: effectiveUser)
        absorbLiveRepositories(starred, extraChannel: nil)
        let hydrated = starred.map { projectsByID[$0.id] ?? $0 }
        engagement.mergeSyncedGitHubStars(hydrated, username: effectiveUser)
        return hydrated.count
    }

    func adjustLocalStarCount(for repoID: String, delta: Int) {
        let key = repoID.lowercased()
        guard var proj = projectsByID[key] else { return }
        proj.stars = max(0, proj.stars + delta)
        projectsByID[key] = proj
    }

    func clearFeedCaches() async {
        await FeedCacheStore.shared.clearAll()
        feeds.removeAll()
        recentShownOrder.removeAll()
        recentShownSet.removeAll()
    }

    func absorbLiveRepositories(_ incoming: [RepoProject], extraChannel: DiscoveryChannel?) {
        for var remote in incoming {
            if let extraChannel, !remote.channels.contains(extraChannel) {
                remote.channels.append(extraChannel)
            }
            if var existing = projectsByID[remote.id] {
                if remote.stars > 0 { existing.stars = remote.stars }
                if remote.forks > 0 { existing.forks = remote.forks }
                if existing.ownerAvatarURL == nil || existing.ownerAvatarURL?.isEmpty == true {
                    existing.ownerAvatarURL = remote.ownerAvatarURL
                }
                if existing.defaultBranch.isEmpty && !remote.defaultBranch.isEmpty {
                    existing.defaultBranch = remote.defaultBranch
                }
                if existing.license.isEmpty && !remote.license.isEmpty {
                    existing.license = remote.license
                }
                if existing.homepageURL == nil, let hp = remote.homepageURL, !hp.isEmpty {
                    existing.homepageURL = hp
                }
                if let issues = remote.openIssuesCount {
                    existing.openIssuesCount = issues
                }
                if let pushed = remote.pushedAtISO, !pushed.isEmpty {
                    existing.pushedAtISO = pushed
                    existing.updatedAtISO = pushed
                } else if existing.updatedAtISO.isEmpty && !remote.updatedAtISO.isEmpty {
                    existing.updatedAtISO = remote.updatedAtISO
                }
                if let todayBadge = remote.starsTodayText, !todayBadge.isEmpty {
                    existing.starsTodayText = todayBadge
                }
                if remote.starsDelta1d > 0 {
                    existing.starsDelta1d = remote.starsDelta1d
                }
                if existing.hashtags.isEmpty && !remote.hashtags.isEmpty {
                    existing.hashtags = remote.hashtags
                }
                if existing.englishDescription.isEmpty && !remote.englishDescription.isEmpty {
                    existing.englishDescription = remote.englishDescription
                    if !existing.hasChineseEditorial {
                        existing.chineseHeadline = remote.chineseHeadline
                        existing.chineseEditorial = remote.chineseEditorial
                    }
                }
                for ch in remote.channels where !existing.channels.contains(ch) {
                    existing.channels.append(ch)
                }
                projectsByID[existing.id] = existing
            } else {
                projectsByID[remote.id] = remote
                catalogOrder.append(remote.id)
            }
        }
    }
}

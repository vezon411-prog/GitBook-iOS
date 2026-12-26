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

/// Pure deterministic query planner for Discover, Latest, Following & Trending feeds.
enum FeedPlanBuilder {
    static func languageQualifier(_ language: String?) -> String {
        guard let language, !language.isEmpty, language != "全部" else { return "" }
        let safe = language.replacingOccurrences(of: "\"", with: "")
        return " language:\"\(safe)\""
    }

    static func discoverPlan(channel: DiscoveryChannel, language: String?, seed: UInt64) -> [FeedSourceStep] {
        let lang = (language == nil || language == "全部") ? nil : language
        let langQ = languageQualifier(lang)
        let d14 = GBDateQuery.daysAgo(14)
        let d30 = GBDateQuery.daysAgo(30)
        let d45 = GBDateQuery.daysAgo(45)
        let d90 = GBDateQuery.daysAgo(90)
        let d180 = GBDateQuery.daysAgo(180)
        let starFloor = lang == nil ? 120 : 25

        if channel == .recommended {
            var pool: [FeedSourceStep] = [
                .trending(since: .daily, language: lang),
                .search(query: "created:>\(d30) stars:>\(starFloor)\(langQ)", sort: "stars", perPage: 30, maxPages: 4),
                .trending(since: .weekly, language: lang),
                .search(query: "stars:1000..15000 pushed:>\(d30)\(langQ)", sort: "stars", perPage: 30, maxPages: 4),
                .trending(since: .monthly, language: lang),
                .search(query: "stars:>2500 pushed:>\(d14)\(langQ)", sort: "updated", perPage: 30, maxPages: 4),
                .search(query: "created:>\(d90) stars:>\(lang == nil ? 350 : 60)\(langQ)", sort: "stars", perPage: 30, maxPages: 4),
                .search(query: "stars:300..2500 pushed:>\(d45)\(langQ)", sort: "stars", perPage: 30, maxPages: 4)
            ]

            var topics = DiscoveryChannel.allTopicPool
            var rng = GBSeededGenerator(seed: seed &+ 0x517CC1B727220A95)
            topics.shuffle(using: &rng)
            for topic in topics.prefix(12) {
                pool.append(
                    .search(
                        query: "topic:\(topic) stars:>\(lang == nil ? 200 : 30) pushed:>\(d180)\(langQ)",
                        sort: "stars",
                        perPage: 30,
                        maxPages: 2
                    )
                )
            }

            if seed <= 1 {
                return pool
            }

            // On pull-to-refresh ("换一批"), deterministically shuffle & rotate away from daily trending
            // so every pull visibly delivers a genuinely new top batch of repositories.
            var shuffleRng = GBSeededGenerator(seed: seed)
            var refreshed = pool
            refreshed.shuffle(using: &shuffleRng)
            if let first = refreshed.first, first == .trending(since: .daily, language: lang), refreshed.count > 1 {
                refreshed.swapAt(0, 1)
            }
            return refreshed
        }

        // Specific channel: every topic in channel.topicPool gets paginated, shuffled per refresh seed.
        var topics = channel.topicPool
        if seed > 1 {
            var rng = GBSeededGenerator(seed: seed)
            topics.shuffle(using: &rng)
        }
        let sortMode: String = (seed % 2 == 0) ? "updated" : "stars"
        let recencyClause = (seed % 3 == 0) ? " pushed:>\(d90)" : " pushed:>\(d180)"

        var steps: [FeedSourceStep] = topics.map { topic in
            .search(
                query: "topic:\(topic) stars:>\(starFloor)\(recencyClause)\(langQ)",
                sort: sortMode,
                perPage: 30,
                maxPages: 3
            )
        }
        // Broad fallback at the tail so niche language + channel combinations still paginate deeply
        if let primaryTopic = topics.first {
            steps.append(
                .search(
                    query: "topic:\(primaryTopic) stars:>15\(langQ)",
                    sort: "stars",
                    perPage: 30,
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
        let minNew = lang == nil ? 25 : 5

        let base: [FeedSourceStep] = [
            .search(query: "created:>\(d14) stars:>\(minNew)\(langQ)", sort: "stars", perPage: 30, maxPages: 4),
            .search(query: "created:>\(d7) stars:>\(max(3, minNew / 2))\(langQ)", sort: "updated", perPage: 30, maxPages: 4),
            .search(query: "pushed:>\(d3) stars:>\(lang == nil ? 300 : 40)\(langQ)", sort: "updated", perPage: 30, maxPages: 4),
            .search(query: "created:>\(d30) stars:>\(lang == nil ? 80 : 15)\(langQ)", sort: "stars", perPage: 30, maxPages: 4)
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

        // GitHub Search ORs repeated `user:` qualifiers cleanly; batch 6 per query to stay well under query length limits.
        var steps: [FeedSourceStep] = []
        var idx = 0
        while idx < cleaned.count {
            let chunk = cleaned[idx..<min(cleaned.count, idx + 6)]
            let usersClause = chunk.map { "user:\($0)" }.joined(separator: " ")
            steps.append(.search(query: "\(usersClause)\(langQ)", sort: "updated", perPage: 30, maxPages: 4))
            idx += 6
        }
        return steps
    }

    static func trendingPlan(period: TrendingPeriod, language: String?) -> [FeedSourceStep] {
        let lang = (language == nil || language == "全部") ? nil : language
        let langQ = languageQualifier(lang)
        let d2 = GBDateQuery.daysAgo(2)
        let d3 = GBDateQuery.daysAgo(3)
        let d7 = GBDateQuery.daysAgo(7)
        let d14 = GBDateQuery.daysAgo(14)

        switch period {
        case .oneDay:
            return [
                .trending(since: .daily, language: lang),
                .search(query: "created:>\(d2) stars:>\(lang == nil ? 15 : 3)\(langQ)", sort: "stars", perPage: 30, maxPages: 4),
                .search(query: "pushed:>\(d2) stars:>\(lang == nil ? 500 : 50)\(langQ)", sort: "stars", perPage: 30, maxPages: 3)
            ]
        case .threeDays:
            return [
                .search(query: "created:>\(d3) stars:>\(lang == nil ? 20 : 5)\(langQ)", sort: "stars", perPage: 30, maxPages: 4),
                .trending(since: .daily, language: lang),
                .search(query: "created:>\(d7) stars:>\(lang == nil ? 40 : 8)\(langQ)", sort: "stars", perPage: 30, maxPages: 3)
            ]
        case .sevenDays:
            return [
                .trending(since: .weekly, language: lang),
                .search(query: "created:>\(d7) stars:>\(lang == nil ? 40 : 8)\(langQ)", sort: "stars", perPage: 30, maxPages: 4),
                .trending(since: .monthly, language: lang)
            ]
        case .allTime:
            let primaryFloor = lang == nil ? 20_000 : 300
            let secondaryFloor = lang == nil ? 5_000 : 50
            return [
                .search(query: "stars:>\(primaryFloor)\(langQ)", sort: "stars", perPage: 30, maxPages: 6),
                .search(query: "stars:>\(secondaryFloor)\(langQ)", sort: "stars", perPage: 30, maxPages: 4)
            ]
        case .latest:
            return [
                .search(query: "created:>\(d7) stars:>\(lang == nil ? 15 : 3)\(langQ)", sort: "stars", perPage: 30, maxPages: 4),
                .search(query: "created:>\(d14) stars:>\(lang == nil ? 30 : 5)\(langQ)", sort: "updated", perPage: 30, maxPages: 4)
            ]
        }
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

        // While initial live load is in flight and cache is empty, let View display crisp skeleton cards.
        if state == nil || state?.isLoading == true {
            return []
        }

        // Offline / error fallback: never leave the user with an empty broken page when offline.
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

    // MARK: - Live Feed Lifecycle (Initial Load, Pull-to-Refresh "换一批", Infinite Load More)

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
        await ensureLoaded(key: key, extraChannel: extraChannel) { seed in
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
        // Discover & Latest rotate seed on pull-to-refresh ("换一批"); Following re-fetches freshest updates.
        let rotateSeed = (topTab != .following)
        await performRefresh(key: key, rotateSeed: rotateSeed, extraChannel: extraChannel) { seed in
            self.homePlan(topTab: topTab, channel: channel, followedOwners: owners, seed: seed)
        }
    }

    func loadMoreHome(topTab: HomeTopFeedTab, channel: DiscoveryChannel, engagement: UserEngagementStore) async {
        let key = homeFeedKey(topTab: topTab, channel: channel, followedOwners: engagement.followedOwners)
        let owners = Array(engagement.followedOwners)
        let extraChannel: DiscoveryChannel? = (topTab == .discover) ? channel : nil
        await performLoadMore(key: key, extraChannel: extraChannel) { seed in
            self.homePlan(topTab: topTab, channel: channel, followedOwners: owners, seed: seed)
        }
    }

    func loadTrendingIfNeeded(period: TrendingPeriod) async {
        let key = trendingFeedKey(period: period)
        let lang = selectedLanguageFilter
        await ensureLoaded(key: key, extraChannel: nil) { _ in
            FeedPlanBuilder.trendingPlan(period: period, language: lang)
        }
    }

    func refreshTrending(period: TrendingPeriod) async {
        let key = trendingFeedKey(period: period)
        let lang = selectedLanguageFilter
        await performRefresh(key: key, rotateSeed: false, extraChannel: nil) { _ in
            FeedPlanBuilder.trendingPlan(period: period, language: lang)
        }
    }

    func loadMoreTrending(period: TrendingPeriod) async {
        let key = trendingFeedKey(period: period)
        let lang = selectedLanguageFilter
        await performLoadMore(key: key, extraChannel: nil) { _ in
            FeedPlanBuilder.trendingPlan(period: period, language: lang)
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

    // MARK: - Core Paginated Engine

    private func ensureLoaded(
        key: String,
        extraChannel: DiscoveryChannel?,
        planBuilder: @escaping (UInt64) -> [FeedSourceStep]
    ) async {
        var state = feeds[key] ?? FeedState()

        // 1. Hydrate disk cache immediately so repeat launches feel instant even on slow networks.
        if !state.hasHydratedCache {
            state.hasHydratedCache = true
            if let snapshot = await FeedCacheStore.shared.load(key), !snapshot.items.isEmpty {
                absorbLiveRepositories(snapshot.items, extraChannel: extraChannel)
                state.itemIDs = snapshot.items.map(\.id)
                state.seed = snapshot.seed
                state.planIndex = snapshot.planIndex
                state.nextPage = snapshot.nextPage
                state.hasMore = snapshot.hasMore
                state.lastUpdatedAt = snapshot.savedAt
            }
            feeds[key] = state
        }

        // 2. Skip network hit if we already fetched live data in this session and have items.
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

        let plan = planBuilder(state.seed)
        await fetchNextAvailableBatch(
            key: key,
            epoch: epoch,
            plan: plan,
            startingPlanIndex: 0,
            startingPage: 1,
            replaceExisting: true,
            avoidLeadingIDs: [],
            extraChannel: extraChannel,
            isRefresh: false
        )
    }

    private func performRefresh(
        key: String,
        rotateSeed: Bool,
        extraChannel: DiscoveryChannel?,
        planBuilder: @escaping (UInt64) -> [FeedSourceStep]
    ) async {
        let epoch = (feedEpoch[key] ?? 0) &+ 1
        feedEpoch[key] = epoch

        var state = feeds[key] ?? FeedState()
        let previousTopIDs = Set(state.itemIDs.prefix(16))
        if rotateSeed {
            state.seed = state.seed &+ 1
        }
        state.isRefreshing = true
        state.errorMessage = nil
        state.statusNotice = nil
        feeds[key] = state

        let plan = planBuilder(state.seed)
        await fetchNextAvailableBatch(
            key: key,
            epoch: epoch,
            plan: plan,
            startingPlanIndex: 0,
            startingPage: 1,
            replaceExisting: true,
            avoidLeadingIDs: rotateSeed ? previousTopIDs : [],
            extraChannel: extraChannel,
            isRefresh: true
        )
    }

    private func performLoadMore(
        key: String,
        extraChannel: DiscoveryChannel?,
        planBuilder: @escaping (UInt64) -> [FeedSourceStep]
    ) async {
        var state = feeds[key] ?? FeedState()
        guard !state.isLoading, !state.isRefreshing, !state.isLoadingMore, state.hasMore else { return }

        let epoch = feedEpoch[key] ?? 0
        state.isLoadingMore = true
        state.errorMessage = nil
        feeds[key] = state

        let plan = planBuilder(state.seed)
        await fetchNextAvailableBatch(
            key: key,
            epoch: epoch,
            plan: plan,
            startingPlanIndex: state.planIndex,
            startingPage: state.nextPage,
            replaceExisting: false,
            avoidLeadingIDs: [],
            extraChannel: extraChannel,
            isRefresh: false
        )
    }

    private func fetchNextAvailableBatch(
        key: String,
        epoch: UInt64,
        plan: [FeedSourceStep],
        startingPlanIndex: Int,
        startingPage: Int,
        replaceExisting: Bool,
        avoidLeadingIDs: Set<String>,
        extraChannel: DiscoveryChannel?,
        isRefresh: Bool
    ) async {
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
        let maxAttempts = 5

        while planIdx < plan.count && attempts < maxAttempts {
            if Task.isCancelled || (feedEpoch[key] ?? 0) != epoch { return }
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
                    // Every repo on this page was already rendered — advance smoothly to the next slot!
                    collected = []
                    continue
                } else if !collected.isEmpty {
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

        if !collected.isEmpty {
            absorbLiveRepositories(collected, extraChannel: extraChannel)

            if replaceExisting {
                var ordered: [String] = []
                var seen = Set<String>()
                let freshFirst = collected.filter { !avoidLeadingIDs.contains($0.id) }
                let repeatsLater = collected.filter { avoidLeadingIDs.contains($0.id) }
                for item in (freshFirst + repeatsLater) where seen.insert(item.id).inserted {
                    ordered.append(item.id)
                }
                state.itemIDs = ordered
                if isRefresh {
                    let notice = "已换一批 · 加载 \(ordered.count) 个 GitHub 实时项目"
                    state.statusNotice = notice
                    Task { [weak self] in
                        try? await Task.sleep(nanoseconds: 3_200_000_000)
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
            state.hasMore = planIdx < plan.count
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
            if let lastError {
                state.errorMessage = lastError.localizedDescription
            } else {
                state.planIndex = planIdx
                state.nextPage = page
                state.hasMore = planIdx < plan.count
            }
            feeds[key] = state
        }
    }

    // MARK: - Single Repo Hydration, Live Search & Star Sync

    func hydrateRepositoryIfNeeded(_ project: RepoProject) async {
        // Hydrate full metadata when scraped from trending or lacking license/defaultBranch/openIssues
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
        perPage: Int = 24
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

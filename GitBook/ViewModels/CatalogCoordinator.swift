import Foundation
import Combine

@MainActor
final class CatalogCoordinator: ObservableObject {
    @Published private(set) var projectsByID: [String: RepoProject] = [:]
    @Published private(set) var catalogOrder: [String] = []
    @Published var isRefreshingLive: Bool = false
    @Published var liveBannerMessage: String?
    @Published var selectedLanguageFilter: String?

    init() {
        var map: [String: RepoProject] = [:]
        var order: [String] = []
        // Exact default order matching video Home & Favorites showcase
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
    }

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
        let langs = Set(projectsByID.values.map { $0.language }.filter { !$0.isEmpty })
        return ["全部"] + langs.sorted()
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

    // MARK: - Pre-Ordered Feed Queries (Pure Read-Only — Zero @Published Mutations in body!)

    func projectsForHome(
        topTab: HomeTopFeedTab,
        channel: DiscoveryChannel,
        engagement: UserEngagementStore
    ) -> [RepoProject] {
        let merged = readMergedMapAndOrder(engagement: engagement)
        var base: [RepoProject] = merged.order.compactMap { merged.map[$0] }

        if let lang = selectedLanguageFilter, lang != "全部" {
            base = base.filter { $0.language.caseInsensitiveCompare(lang) == .orderedSame }
        }

        switch topTab {
        case .following:
            let followed = engagement.followedOwners
            return base.filter { followed.contains($0.owner.lowercased()) }
        case .latest:
            return base.sorted { $0.updatedAtISO > $1.updatedAtISO }
        case .discover:
            // On Discover -> 推荐, lead with MochiDiffusion & LocalSend & CodeEdit matching crop_home_phone.png
            let homeDiscoverOrder = [
                "mochidiffusion/mochidiffusion",
                "localsend/localsend",
                "codeeditapp/codeedit",
                "excalidraw/excalidraw"
            ]
            var filtered = channel == .recommended
                ? base
                : base.filter { $0.channels.contains(channel) || $0.hashtags.contains(where: { $0.caseInsensitiveCompare(channel.rawValue) == .orderedSame }) }

            if channel == .recommended {
                filtered.sort { lhs, rhs in
                    let li = homeDiscoverOrder.firstIndex(of: lhs.id) ?? 999
                    let ri = homeDiscoverOrder.firstIndex(of: rhs.id) ?? 999
                    if li != ri { return li < ri }
                    return (merged.order.firstIndex(of: lhs.id) ?? 999) < (merged.order.firstIndex(of: rhs.id) ?? 999)
                }
            }
            return filtered
        }
    }

    func projectsForTrending(period: TrendingPeriod) -> [RepoProject] {
        var base = Array(projectsByID.values)
        if let lang = selectedLanguageFilter, lang != "全部" {
            base = base.filter { $0.language.caseInsensitiveCompare(lang) == .orderedSame }
        }

        switch period {
        case .allTime:
            // Match exact top-6 visual sequence of f_013.png ("总榜"), then strictly by stars descending
            let videoAllTimePinned = [
                "codecrafters-io/build-your-own-x",
                "sindresorhus/awesome",
                "morluto/rea",
                "public-apis/public-apis",
                "ebookfoundation/free-programming-books",
                "freecodecamp/freecodecamp"
            ]
            return base.sorted { lhs, rhs in
                let li = videoAllTimePinned.firstIndex(of: lhs.id)
                let ri = videoAllTimePinned.firstIndex(of: rhs.id)
                if let li, let ri { return li < ri }
                if li != nil { return true }
                if ri != nil { return false }
                return lhs.stars > rhs.stars
            }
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

        // Preserve showcase order (LocalSend, CodeEdit, Mochi Diffusion, Excalidraw) matching f_008.png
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

    func localSearch(query: String) -> [RepoProject] {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !q.isEmpty else {
            return catalogOrder.compactMap { projectsByID[$0] }
        }
        return catalogOrder.compactMap { projectsByID[$0] }.filter { proj in
            proj.name.lowercased().contains(q)
                || proj.owner.lowercased().contains(q)
                || proj.chineseHeadline.lowercased().contains(q)
                || proj.chineseEditorial.lowercased().contains(q)
                || proj.language.lowercased().contains(q)
                || proj.hashtags.contains(where: { $0.lowercased().contains(q) })
        }
    }

    // MARK: - Live GitHub REST API Sync (Non-Blocking & Preserves Curated Chinese Guides)

    func refreshLiveChannel(_ channel: DiscoveryChannel) async {
        guard !isRefreshingLive else { return }
        isRefreshingLive = true
        defer { isRefreshingLive = false }

        do {
            let liveItems = try await GitHubAPIService.shared.searchRepositories(
                query: channel.githubSearchQuery,
                sort: "stars",
                perPage: 16
            )
            absorbLiveRepositories(liveItems, extraChannel: channel)
            liveBannerMessage = "已同步 GitHub 实时开源项目（\(liveItems.count) 项）"
        } catch {
            liveBannerMessage = error.localizedDescription
        }
    }

    private static let isoQueryDateFormatter: DateFormatter = {
        let fmt = DateFormatter()
        fmt.locale = Locale(identifier: "en_US_POSIX")
        fmt.dateFormat = "yyyy-MM-dd"
        return fmt
    }()

    func refreshLiveTrending(period: TrendingPeriod) async {
        guard !isRefreshingLive else { return }
        isRefreshingLive = true
        defer { isRefreshingLive = false }

        let query: String
        let sort: String
        let cal = Calendar(identifier: .gregorian)
        let fmt = Self.isoQueryDateFormatter

        switch period {
        case .allTime:
            query = "stars:>120000"
            sort = "stars"
        case .oneDay:
            let d = cal.date(byAdding: .day, value: -2, to: Date()) ?? Date()
            query = "created:>\(fmt.string(from: d)) stars:>25"
            sort = "stars"
        case .threeDays:
            let d = cal.date(byAdding: .day, value: -4, to: Date()) ?? Date()
            query = "created:>\(fmt.string(from: d)) stars:>60"
            sort = "stars"
        case .sevenDays:
            let d = cal.date(byAdding: .day, value: -8, to: Date()) ?? Date()
            query = "created:>\(fmt.string(from: d)) stars:>120"
            sort = "stars"
        case .latest:
            let d = cal.date(byAdding: .day, value: -14, to: Date()) ?? Date()
            query = "pushed:>\(fmt.string(from: d)) stars:>500"
            sort = "updated"
        }

        do {
            let liveItems = try await GitHubAPIService.shared.searchRepositories(query: query, sort: sort, perPage: 16)
            absorbLiveRepositories(liveItems, extraChannel: nil)
            liveBannerMessage = "已刷新 GitHub \(period.rawValue)实时数据"
        } catch {
            liveBannerMessage = error.localizedDescription
        }
    }

    func searchGitHubLive(query: String) async -> [RepoProject] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return [] }
        do {
            let liveItems = try await GitHubAPIService.shared.searchRepositories(query: trimmed, sort: "stars", perPage: 18)
            absorbLiveRepositories(liveItems, extraChannel: nil)
            return liveItems.map { projectsByID[$0.id] ?? $0 }
        } catch {
            liveBannerMessage = error.localizedDescription
            return []
        }
    }

    func syncPublicUserStars(username: String, engagement: UserEngagementStore) async throws -> Int {
        let starred = try await GitHubAPIService.shared.fetchPublicUserStarredRepos(username: username)
        absorbLiveRepositories(starred, extraChannel: nil)
        let hydrated = starred.map { projectsByID[$0.id] ?? $0 }
        engagement.mergeSyncedGitHubStars(hydrated, username: username)
        return hydrated.count
    }

    func adjustLocalStarCount(for repoID: String, delta: Int) {
        let key = repoID.lowercased()
        guard var proj = projectsByID[key] else { return }
        proj.stars = max(0, proj.stars + delta)
        projectsByID[key] = proj
    }

    func absorbLiveRepositories(_ incoming: [RepoProject], extraChannel: DiscoveryChannel?) {
        for var remote in incoming {
            if let extraChannel, !remote.channels.contains(extraChannel) {
                remote.channels.append(extraChannel)
            }
            if var existing = projectsByID[remote.id] {
                // Keep rich curated Chinese headline, editorial & poster while updating live stars/forks
                existing.stars = max(existing.stars, remote.stars)
                existing.forks = max(existing.forks, remote.forks)
                if existing.ownerAvatarURL == nil {
                    existing.ownerAvatarURL = remote.ownerAvatarURL
                }
                projectsByID[existing.id] = existing
            } else {
                projectsByID[remote.id] = remote
                catalogOrder.append(remote.id)
            }
        }
    }
}

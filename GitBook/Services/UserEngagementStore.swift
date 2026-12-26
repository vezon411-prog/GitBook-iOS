import Foundation
import Combine

/// Persists strictly separated collections ("本机收藏、喜欢和 GitHub Stars 分开看"), followed authors, comments, search history & custom channels.
@MainActor
final class UserEngagementStore: ObservableObject {
    @Published private(set) var bookmarkedIDs: Set<String> = []
    @Published private(set) var likedIDs: Set<String> = []
    @Published private(set) var githubStarredIDs: Set<String> = []
    @Published private(set) var followedOwners: Set<String> = []
    @Published private(set) var recentViewedIDs: [String] = []
    @Published private(set) var recentSearches: [String] = []
    @Published private(set) var activeChannels: [DiscoveryChannel] = DiscoveryChannel.defaultHomeChannels
    @Published private(set) var customProjects: [RepoProject] = []
    @Published private(set) var cachedExternalProjects: [String: RepoProject] = [:]
    @Published private(set) var userCommentsByRepo: [String: [DiscussionComment]] = [:]
    @Published var githubUsername: String = ""
    @Published var appearance: AppearancePreference = .system {
        didSet { persistSnapshot() }
    }

    private let storageKey = "gitbook_user_engagement_v1"
    private let defaults: UserDefaults

    private struct PersistedPayload: Codable {
        var didSeedInitialShowcase: Bool
        var bookmarkedIDs: [String]
        var likedIDs: [String]
        var githubStarredIDs: [String]
        var followedOwners: [String]
        var recentViewedIDs: [String]
        var recentSearches: [String]?
        var activeChannels: [DiscoveryChannel]
        var customProjects: [RepoProject]
        var cachedExternalProjects: [String: RepoProject]?
        var userCommentsByRepo: [String: [DiscussionComment]]
        var githubUsername: String
        var appearance: AppearancePreference
    }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        if ProcessInfo.processInfo.arguments.contains("--uitesting-reset") {
            defaults.removeObject(forKey: storageKey)
            KeychainTokenStore.deleteToken()
        }
        loadFromDisk()
    }

    // MARK: - Queries

    func isBookmarked(_ repoID: String) -> Bool {
        bookmarkedIDs.contains(repoID.lowercased())
    }

    func isLiked(_ repoID: String) -> Bool {
        likedIDs.contains(repoID.lowercased())
    }

    func isGitHubStarred(_ repoID: String) -> Bool {
        githubStarredIDs.contains(repoID.lowercased())
    }

    func isFollowingOwner(_ owner: String) -> Bool {
        followedOwners.contains(owner.lowercased())
    }

    func mergedComments(for project: RepoProject) -> [DiscussionComment] {
        let local = userCommentsByRepo[project.id] ?? []
        return local + project.seedComments
    }

    // MARK: - Mutations (Strictly Isolated Buckets)

    func toggleBookmark(for repoID: String, snapshot: RepoProject? = nil) {
        let key = repoID.lowercased()
        if bookmarkedIDs.contains(key) {
            bookmarkedIDs.remove(key)
        } else {
            bookmarkedIDs.insert(key)
            if let snapshot { cachedExternalProjects[snapshot.id] = snapshot }
        }
        persistSnapshot()
    }

    func toggleLike(for repoID: String, snapshot: RepoProject? = nil) {
        let key = repoID.lowercased()
        if likedIDs.contains(key) {
            likedIDs.remove(key)
        } else {
            likedIDs.insert(key)
            if let snapshot { cachedExternalProjects[snapshot.id] = snapshot }
        }
        persistSnapshot()
    }

    @discardableResult
    func toggleGitHubStar(for repoID: String, snapshot: RepoProject? = nil) -> Bool {
        let key = repoID.lowercased()
        let nowStarred: Bool
        if githubStarredIDs.contains(key) {
            githubStarredIDs.remove(key)
            nowStarred = false
        } else {
            githubStarredIDs.insert(key)
            if let snapshot { cachedExternalProjects[snapshot.id] = snapshot }
            nowStarred = true
        }
        persistSnapshot()
        return nowStarred
    }

    func mergeSyncedGitHubStars(_ projects: [RepoProject], username: String? = nil) {
        for proj in projects {
            githubStarredIDs.insert(proj.id)
            cachedExternalProjects[proj.id] = proj
        }
        if let username = username?.trimmingCharacters(in: .whitespacesAndNewlines), !username.isEmpty {
            githubUsername = username
        }
        persistSnapshot()
    }

    func updateGitHubUsername(_ username: String) {
        let cleaned = username.trimmingCharacters(in: .whitespacesAndNewlines)
        guard cleaned != githubUsername else { return }
        githubUsername = cleaned
        persistSnapshot()
    }

    func toggleFollowOwner(_ owner: String) {
        let key = owner.lowercased()
        if followedOwners.contains(key) {
            followedOwners.remove(key)
        } else {
            followedOwners.insert(key)
        }
        persistSnapshot()
    }

    func recordRecentView(_ repoID: String, snapshot: RepoProject? = nil) {
        let key = repoID.lowercased()
        if let snapshot {
            cachedExternalProjects[snapshot.id] = snapshot
        }
        recentViewedIDs.removeAll { $0 == key }
        recentViewedIDs.insert(key, at: 0)
        if recentViewedIDs.count > 40 {
            recentViewedIDs = Array(recentViewedIDs.prefix(40))
        }
        persistSnapshot()
    }

    func clearRecentHistory() {
        recentViewedIDs.removeAll()
        persistSnapshot()
    }

    func recordRecentSearch(_ rawQuery: String) {
        let trimmed = rawQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.count >= 2 else { return }
        let safe = String(trimmed.prefix(80))
        recentSearches.removeAll { $0.caseInsensitiveCompare(safe) == .orderedSame }
        recentSearches.insert(safe, at: 0)
        if recentSearches.count > 15 {
            recentSearches = Array(recentSearches.prefix(15))
        }
        persistSnapshot()
    }

    func removeRecentSearch(_ query: String) {
        recentSearches.removeAll { $0.caseInsensitiveCompare(query) == .orderedSame }
        persistSnapshot()
    }

    func clearRecentSearches() {
        recentSearches.removeAll()
        persistSnapshot()
    }

    func addComment(to repoID: String, text: String) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        let safeText = String(trimmed.prefix(500))
        let authorName = githubUsername.isEmpty ? "本机开发者" : githubUsername
        let comment = DiscussionComment(
            id: UUID().uuidString,
            author: authorName,
            avatarSymbol: "person.crop.circle.fill",
            content: safeText,
            dateText: "刚刚",
            likes: 0
        )
        var list = userCommentsByRepo[repoID.lowercased()] ?? []
        list.insert(comment, at: 0)
        userCommentsByRepo[repoID.lowercased()] = list
        persistSnapshot()
    }

    func toggleChannel(_ channel: DiscoveryChannel) {
        guard channel != .recommended else { return }
        if let idx = activeChannels.firstIndex(of: channel) {
            activeChannels.remove(at: idx)
        } else {
            activeChannels.append(channel)
        }
        persistSnapshot()
    }

    func addOrUpdateCustomProject(_ project: RepoProject) {
        customProjects.removeAll { $0.id == project.id }
        customProjects.insert(project, at: 0)
        cachedExternalProjects[project.id] = project
        bookmarkedIDs.insert(project.id)
        persistSnapshot()
    }

    // MARK: - Persistence

    private func loadFromDisk() {
        if let data = defaults.data(forKey: storageKey),
           let decoded = try? JSONDecoder().decode(PersistedPayload.self, from: data) {
            bookmarkedIDs = Set(decoded.bookmarkedIDs)
            likedIDs = Set(decoded.likedIDs)
            githubStarredIDs = Set(decoded.githubStarredIDs)
            followedOwners = Set(decoded.followedOwners)
            recentViewedIDs = decoded.recentViewedIDs
            recentSearches = decoded.recentSearches ?? []
            activeChannels = decoded.activeChannels.isEmpty ? DiscoveryChannel.defaultHomeChannels : decoded.activeChannels
            customProjects = decoded.customProjects
            cachedExternalProjects = decoded.cachedExternalProjects ?? [:]
            userCommentsByRepo = decoded.userCommentsByRepo
            githubUsername = decoded.githubUsername
            appearance = decoded.appearance
            return
        }

        // First-launch seed matching showcase while keeping all 3 buckets strictly separated & editable
        bookmarkedIDs = [
            "localsend/localsend",
            "codeeditapp/codeedit",
            "mochidiffusion/mochidiffusion",
            "excalidraw/excalidraw"
        ]
        likedIDs = [
            "mochidiffusion/mochidiffusion"
        ]
        githubStarredIDs = [
            "mochidiffusion/mochidiffusion",
            "codecrafters-io/build-your-own-x",
            "sindresorhus/awesome"
        ]
        followedOwners = [
            "localsend",
            "codeeditapp"
        ]
        activeChannels = DiscoveryChannel.defaultHomeChannels
        persistSnapshot()
    }

    func persistSnapshot() {
        let payload = PersistedPayload(
            didSeedInitialShowcase: true,
            bookmarkedIDs: Array(bookmarkedIDs).sorted(),
            likedIDs: Array(likedIDs).sorted(),
            githubStarredIDs: Array(githubStarredIDs).sorted(),
            followedOwners: Array(followedOwners).sorted(),
            recentViewedIDs: recentViewedIDs,
            recentSearches: recentSearches,
            activeChannels: activeChannels,
            customProjects: customProjects,
            cachedExternalProjects: cachedExternalProjects,
            userCommentsByRepo: userCommentsByRepo,
            githubUsername: githubUsername,
            appearance: appearance
        )
        if let encoded = try? JSONEncoder().encode(payload) {
            defaults.set(encoded, forKey: storageKey)
        }
    }
}

import Foundation

struct ReadmeMedia: Codable, Equatable, Sendable {
    let cover: String?
    let gallery: [String]

    static let empty = ReadmeMedia(cover: nil, gallery: [])
}

/// Thread-safe synchronous fast mirror so scrolling back over cards renders covers on frame 0 with zero actor hop.
final class ReadmeMediaSyncCache: @unchecked Sendable {
    static let shared = ReadmeMediaSyncCache()
    private let lock = NSLock()
    private var storage: [String: ReadmeMedia] = [:]

    func get(_ id: String) -> ReadmeMedia? {
        lock.lock()
        defer { lock.unlock() }
        return storage[id]
    }

    func set(_ media: ReadmeMedia, for id: String) {
        lock.lock()
        storage[id] = media
        lock.unlock()
    }

    func merge(_ map: [String: ReadmeMedia]) {
        lock.lock()
        storage.merge(map) { current, _ in current }
        lock.unlock()
    }

    func clear() {
        lock.lock()
        storage.removeAll()
        lock.unlock()
    }
}

/// Extracts real screenshots / demo GIFs from a README ("先看效果图") while skipping badges and SVGs.
enum ReadmeMediaExtractor {
    static let markdownImageRegex = try? NSRegularExpression(
        pattern: #"!\[[^\]]*\]\(\s*<?([^)\s>]+)>?(?:\s+(?:"[^"]*"|'[^']*'))?\s*\)"#,
        options: []
    )
    static let htmlImageRegex = try? NSRegularExpression(
        pattern: #"<img\b[^>]*?\bsrc\s*=\s*["']([^"']+)["'][^>]*>"#,
        options: [.caseInsensitive]
    )

    private static let decorativeTokens: [String] = [
        "shields.io", "badge", "badgen", "travis-ci", "circleci", "codecov", "coveralls",
        "/workflows/", "actions/workflow", "opencollective", "buymeacoffee", "ko-fi", "patreon",
        "liberapay", "paypal", "gitter", "discord.com/api", "star-history", "contrib.rocks",
        "contributors-img", "forthebadge", "visitor", "hits.seeyoufarm", "komarev",
        "github-readme-stats", "wakatime", "api.producthunt", "trendshift", "repobeats",
        "codefactor", "sonarcloud", "snyk.io", "deepsource", "app.fossa", "bestpractices",
        "goreportcard", "awesome.re", "zenodo.org", "gitpod.io/button", "vercel.com/button",
        "netlify.com/img", "deploy-button", "deploy-to", "herokucdn", "run.pstmn",
        "colab.research.google.com/assets", "sponsor", "donate", "emoji"
    ]

    private static let preferredCoverTokens: [String] = [
        "screenshot", "screen", "preview", "demo", "showcase", "example", "hero",
        "cover", "snapshot", "capture", ".gif"
    ]

    private struct Reference {
        let location: Int
        let raw: String
    }

    /// Raw `src` values of every image (markdown + HTML) in document order.
    static func rawImageReferences(in text: String) -> [String] {
        let ns = text as NSString
        let range = NSRange(location: 0, length: ns.length)
        var refs: [Reference] = []
        for regex in [markdownImageRegex, htmlImageRegex].compactMap({ $0 }) {
            for match in regex.matches(in: text, options: [], range: range) where match.numberOfRanges > 1 {
                let group = match.range(at: 1)
                guard group.location != NSNotFound else { continue }
                refs.append(Reference(location: match.range.location, raw: ns.substring(with: group)))
            }
        }
        return refs.sorted { $0.location < $1.location }.map(\.raw)
    }

    static func extractImageURLs(from markdown: String, baseURL: String, owner: String, repo: String, limit: Int = 10) -> [String] {
        var seen = Set<String>()
        var output: [String] = []
        for raw in rawImageReferences(in: markdown) {
            guard let url = resolve(raw, baseURL: baseURL, owner: owner, repo: repo),
                  !isDecorative(url),
                  seen.insert(url).inserted else { continue }
            output.append(url)
            if output.count >= limit { break }
        }
        return output
    }

    static func isDecorative(_ url: String) -> Bool {
        let lower = url.lowercased()
        let path = URL(string: lower)?.path ?? lower
        if path.hasSuffix(".svg") || lower.contains(".svg?") || lower.contains("format=svg") {
            return true
        }
        return decorativeTokens.contains { lower.contains($0) }
    }

    static func looksLikeLogo(_ url: String) -> Bool {
        let lower = url.lowercased()
        return ["logo", "icon", "avatar", "favicon", "banner", "wordmark"].contains { lower.contains($0) }
    }

    static func pickCover(from urls: [String]) -> String? {
        var best: (score: Double, url: String)?
        for (index, url) in urls.prefix(6).enumerated() {
            let lower = url.lowercased()
            var score = -Double(index) * 0.4
            if preferredCoverTokens.contains(where: { lower.contains($0) }) { score += 3 }
            if looksLikeLogo(lower) { score -= 2.5 }
            if let current = best, current.score >= score { continue }
            best = (score, url)
        }
        return best?.url
    }

    static func rootBase(_ base: String) -> String {
        guard let url = URL(string: base), let host = url.host else { return base }
        let parts = url.path.split(separator: "/").map(String.init)
        return "https://\(host)/" + parts.prefix(3).joined(separator: "/") + "/"
    }

    static func resolve(_ rawValue: String, baseURL: String, owner: String, repo: String) -> String? {
        var value = rawValue.trimmingCharacters(in: .whitespacesAndNewlines)
        value = value.trimmingCharacters(in: CharacterSet(charactersIn: "<>\"'"))
        guard !value.isEmpty, !value.lowercased().hasPrefix("data:"), !value.hasPrefix("#") else { return nil }
        value = value.replacingOccurrences(of: "&amp;", with: "&")

        if value.hasPrefix("//") { value = "https:" + value }
        if value.lowercased().hasPrefix("http://") { value = "https://" + String(value.dropFirst(7)) }

        var candidate: String
        if value.lowercased().hasPrefix("https://") {
            candidate = value
            if let range = candidate.range(of: "://github.com/"),
               candidate.contains("/blob/") || candidate.contains("/raw/") {
                var parts = String(candidate[range.upperBound...])
                    .split(separator: "/", omittingEmptySubsequences: false)
                    .map(String.init)
                if parts.count > 4, parts[2] == "blob" || parts[2] == "raw" {
                    parts.remove(at: 2)
                    candidate = "https://raw.githubusercontent.com/" + parts.joined(separator: "/")
                }
            }
        } else {
            guard !baseURL.isEmpty else { return nil }
            var path = value
            while path.hasPrefix("./") { path.removeFirst(2) }
            if URL(string: path) == nil {
                path = path.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? path
            }
            if path.hasPrefix("/") {
                candidate = rootBase(baseURL) + String(path.dropFirst())
            } else if let base = URL(string: baseURL), let relative = URL(string: path, relativeTo: base) {
                candidate = relative.absoluteURL.standardized.absoluteString
            } else {
                candidate = baseURL + path
            }
        }

        if URL(string: candidate) == nil {
            candidate = candidate.replacingOccurrences(of: " ", with: "%20")
        }
        guard let url = URL(string: candidate), url.scheme == "https", let host = url.host, !host.isEmpty else {
            return nil
        }
        return url.absoluteString
    }
}

/// Resolves README media per repository with bounded concurrency (max 3), fast 24KB head reads + persistent disk cache.
actor ReadmeMediaResolver {
    static let shared = ReadmeMediaResolver()

    private var memory: [String: ReadmeMedia] = [:]
    private var inFlight: [String: Task<ReadmeMedia?, Never>] = [:]
    private var didLoadDisk = false
    private var activeCount = 0
    private var waiters: [CheckedContinuation<Void, Never>] = []
    private var saveTask: Task<Void, Never>?
    private let maxConcurrent = 3
    private let fileURL: URL

    init() {
        let base = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSTemporaryDirectory())
        fileURL = base.appendingPathComponent("GitBookReadmeMedia_v1.json")
    }

    nonisolated static func cachedSync(_ id: String) -> ReadmeMedia? {
        ReadmeMediaSyncCache.shared.get(id)
    }

    func cached(_ id: String) -> ReadmeMedia? {
        loadDiskIfNeeded()
        return memory[id]
    }

    func media(for project: RepoProject, fullScan: Bool = false) async -> ReadmeMedia {
        loadDiskIfNeeded()
        let id = project.id
        if let hit = memory[id], (!fullScan || !hit.gallery.isEmpty) {
            ReadmeMediaSyncCache.shared.set(hit, for: id)
            return hit
        }
        if let running = inFlight[id] {
            return await running.value ?? .empty
        }
        let owner = project.owner
        let repo = project.name
        let task = Task<ReadmeMedia?, Never>(priority: .utility) {
            await self.acquire()
            let result = await Self.resolveRemote(owner: owner, repo: repo, fullScan: fullScan)
            self.release()
            return result
        }
        inFlight[id] = task
        let result = await task.value
        inFlight[id] = nil
        guard let result else { return .empty }
        memory[id] = result
        ReadmeMediaSyncCache.shared.set(result, for: id)
        scheduleSave()
        return result
    }

    func clearAll() {
        memory.removeAll()
        ReadmeMediaSyncCache.shared.clear()
        try? FileManager.default.removeItem(at: fileURL)
    }

    private static func resolveRemote(owner: String, repo: String, fullScan: Bool) async -> ReadmeMedia? {
        let doc: ReadmeDocument?
        if fullScan {
            doc = try? await GitHubAPIService.shared.fetchReadme(owner: owner, repo: repo, allowAPIFallback: false)
        } else {
            doc = await GitHubAPIService.shared.fetchReadmeHeadForMedia(owner: owner, repo: repo)
        }
        guard let doc else { return nil }
        let urls = ReadmeMediaExtractor.extractImageURLs(from: doc.markdown, baseURL: doc.baseURL, owner: owner, repo: repo)
        return ReadmeMedia(cover: ReadmeMediaExtractor.pickCover(from: urls), gallery: urls)
    }

    private func acquire() async {
        if activeCount < maxConcurrent {
            activeCount += 1
            return
        }
        await withCheckedContinuation { continuation in
            waiters.append(continuation)
        }
    }

    private func release() {
        if waiters.isEmpty {
            activeCount = max(0, activeCount - 1)
        } else {
            waiters.removeFirst().resume()
        }
    }

    private func loadDiskIfNeeded() {
        guard !didLoadDisk else { return }
        didLoadDisk = true
        guard let data = try? Data(contentsOf: fileURL),
              let decoded = try? JSONDecoder().decode([String: ReadmeMedia].self, from: data) else { return }
        memory.merge(decoded) { current, _ in current }
        ReadmeMediaSyncCache.shared.merge(decoded)
    }

    private func scheduleSave() {
        saveTask?.cancel()
        saveTask = Task(priority: .utility) {
            try? await Task.sleep(nanoseconds: 1_500_000_000)
            guard !Task.isCancelled else { return }
            self.flush()
        }
    }

    private func flush() {
        var snapshot = memory
        if snapshot.count > 4_000 {
            snapshot = Dictionary(uniqueKeysWithValues: snapshot.prefix(4_000).map { ($0.key, $0.value) })
        }
        guard let data = try? JSONEncoder().encode(snapshot) else { return }
        try? data.write(to: fileURL, options: .atomic)
    }
}

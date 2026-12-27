import Foundation

enum GitHubAPIError: LocalizedError {
    case invalidRepositorySlug
    case missingIdentity
    case rateLimited(resetAt: Date?)
    case httpError(statusCode: Int)
    case invalidPayload
    case offline(String)

    var errorDescription: String? {
        switch self {
        case .invalidRepositorySlug:
            return "仓库格式应为 owner/repo 或 GitHub 仓库链接"
        case .missingIdentity:
            return "请先填写 GitHub 用户名，或在「我的」中配置访问令牌"
        case .rateLimited(let resetAt):
            guard let resetAt else { return "GitHub 接口限流中，请稍后再试" }
            let seconds = max(1, Int(ceil(resetAt.timeIntervalSinceNow)))
            if seconds > 90 {
                return "GitHub 接口额度已用完，约 \(Int(ceil(Double(seconds) / 60.0))) 分钟后恢复"
            }
            return "GitHub 接口限流中，约 \(seconds) 秒后自动恢复"
        case .httpError(let code):
            switch code {
            case 401: return "GitHub 访问令牌无效或已过期，请在「我的」中重新配置"
            case 403: return "GitHub 拒绝了本次请求（403），请稍后再试"
            case 404: return "仓库不存在、已删除或设为私有"
            case 422: return "没有更多结果了"
            case 451: return "该仓库因法律原因在当前地区不可用"
            default: return "GitHub 接口返回错误（\(code)）"
            }
        case .invalidPayload:
            return "GitHub 返回的数据无法解析"
        case .offline(let reason):
            return "网络连接失败：\(reason)"
        }
    }

    var isRateLimited: Bool {
        if case .rateLimited = self { return true }
        return false
    }
}

struct GitHubSearchPage {
    let items: [RepoProject]
    let totalCount: Int
}

struct ReadmeDocument: Sendable, Equatable {
    let markdown: String
    /// Directory URL used to resolve relative image / link paths inside the README.
    let baseURL: String
}

struct GitHubRateSnapshot: Sendable {
    var coreRemaining: Int?
    var coreLimit: Int?
    var searchRemaining: Int?
    var searchLimit: Int?
    var isAuthenticated: Bool
}

struct GitHubUserProfile: Decodable, Sendable {
    let login: String
    let name: String?
    let avatar_url: String?
    let public_repos: Int?
}

struct GitHubReleaseItem: Decodable, Identifiable, Hashable, Sendable {
    let id: Int
    let tag_name: String
    let name: String?
    let published_at: String?
    let html_url: String
    let body: String?
    let prerelease: Bool?
}

struct GitHubIssueItem: Decodable, Identifiable, Hashable, Sendable {
    struct Author: Decodable, Hashable, Sendable {
        let login: String
    }
    struct PullMarker: Decodable, Hashable, Sendable {
        let url: String?
    }
    let id: Int
    let number: Int
    let title: String
    let state: String
    let comments: Int
    let created_at: String
    let html_url: String
    let user: Author?
    let pull_request: PullMarker?
}

struct GHRepoDTO: Decodable {
    struct OwnerDTO: Decodable {
        let login: String
        let avatar_url: String?
    }
    struct LicenseDTO: Decodable {
        let spdx_id: String?
        let name: String?
    }
    let name: String
    let owner: OwnerDTO
    let description: String?
    let stargazers_count: Int
    let forks_count: Int
    let language: String?
    let license: LicenseDTO?
    let default_branch: String?
    let topics: [String]?
    let updated_at: String?
    let pushed_at: String?
    let homepage: String?
    let open_issues_count: Int?
}

extension RepoProject {
    /// Factory for repositories coming from the GitHub API or the trending page.
    static func makeLive(
        owner: String,
        name: String,
        description: String,
        stars: Int,
        forks: Int,
        language: String,
        license: String,
        defaultBranch: String,
        topics: [String],
        avatarURL: String?,
        homepage: String?,
        openIssues: Int?,
        pushedAt: String?,
        updatedAt: String?,
        starsTodayText: String? = nil,
        starsToday: Int = 0
    ) -> RepoProject {
        let id = "\(owner)/\(name)".lowercased()
        let trimmed = description.trimmingCharacters(in: .whitespacesAndNewlines)
        let lang = language.trimmingCharacters(in: .whitespaces).isEmpty ? "其他" : language
        let headline = trimmed.isEmpty ? "\(name)：来自 \(owner) 的开源项目" : trimmed
        let ratios: [Double] = [0.74, 0.82, 0.9, 1.0, 1.08, 1.18]
        let cleanHomepage = homepage?.trimmingCharacters(in: .whitespacesAndNewlines)
        return RepoProject(
            owner: owner,
            name: name,
            chineseHeadline: headline,
            chineseEditorial: trimmed,
            englishDescription: trimmed,
            stars: stars,
            starsDelta1d: starsToday,
            starsDelta3d: 0,
            starsDelta7d: 0,
            forks: forks,
            language: lang,
            license: license,
            defaultBranch: defaultBranch,
            hashtags: Array(topics.prefix(10)),
            channels: GitHubAPIService.inferChannels(language: lang, topics: topics, description: trimmed),
            posterPreset: .dynamicPastel,
            coverHeightRatio: ratios[GBStableHash.index(id, count: ratios.count)],
            ownerAvatarURL: avatarURL,
            openGraphImageURL: "https://opengraph.githubassets.com/1/\(owner)/\(name)",
            screenshots: [],
            seedRootFiles: [],
            seedTotalRootCount: nil,
            seedReadmeMarkdown: trimmed.isEmpty ? "# \(name)\n" : "# \(name)\n\n\(trimmed)\n",
            seedCommits: [],
            seedComments: [],
            updatedAtISO: pushedAt ?? updatedAt ?? "",
            isLiveFetched: true,
            starsTodayText: starsTodayText,
            homepageURL: (cleanHomepage?.isEmpty ?? true) ? nil : cleanHomepage,
            openIssuesCount: openIssues,
            pushedAtISO: pushedAt
        )
    }
}

/// Thread-safe live GitHub REST v3 client (anonymous guest mode + optional Keychain access key mode).
actor GitHubAPIService {
    static let shared = GitHubAPIService()

    private let session: URLSession
    private var directoryCache: [String: [RepoFileNode]] = [:]
    private var fileTextCache: [String: String] = [:]
    private var readmeCache: [String: ReadmeDocument] = [:]
    private var commitCache: [String: [RepoCommitEvent]] = [:]
    private(set) var lastRateLimitRemaining: Int?
    private var coreRemaining: Int?
    private var coreLimit: Int?
    private var searchRemaining: Int?
    private var searchLimit: Int?
    private var searchResetAt: Date?

    init() {
        let cfg = URLSessionConfiguration.default
        cfg.timeoutIntervalForRequest = 15
        cfg.timeoutIntervalForResource = 30
        cfg.httpMaximumConnectionsPerHost = 6
        cfg.requestCachePolicy = .useProtocolCachePolicy
        self.session = URLSession(configuration: cfg)
    }

    func clearMemoryCaches() {
        directoryCache.removeAll()
        fileTextCache.removeAll()
        readmeCache.removeAll()
        commitCache.removeAll()
    }

    func rateSnapshot() -> GitHubRateSnapshot {
        GitHubRateSnapshot(
            coreRemaining: coreRemaining,
            coreLimit: coreLimit,
            searchRemaining: searchRemaining,
            searchLimit: searchLimit,
            isAuthenticated: Self.activeAccessKey() != nil
        )
    }

    /// Keychain value first; `GB_GITHUB_TOKEN` launch environment is only used by CI UI tests.
    nonisolated static func activeAccessKey() -> String? {
        if let stored = KeychainTokenStore.readToken(), KeychainTokenStore.isValidTokenFormat(stored) {
            return stored
        }
        if let env = ProcessInfo.processInfo.environment["GB_GITHUB_TOKEN"], KeychainTokenStore.isValidTokenFormat(env) {
            return env
        }
        return nil
    }

    // MARK: - Strict Slug & Path Sanitization (Defense Against Path Traversal / SSRF)

    nonisolated static func parseOwnerAndRepo(from rawInput: String) -> (owner: String, repo: String)? {
        var cleaned = rawInput.trimmingCharacters(in: .whitespacesAndNewlines)
        if let url = URL(string: cleaned),
           let host = url.host?.lowercased(),
           host == "github.com" || host == "www.github.com" {
            let parts = url.pathComponents.filter { $0 != "/" && !$0.isEmpty }
            if parts.count >= 2 {
                cleaned = "\(parts[0])/\(parts[1])"
            }
        }
        if cleaned.hasSuffix(".git") {
            cleaned = String(cleaned.dropLast(4))
        }
        let segments = cleaned.split(separator: "/", omittingEmptySubsequences: false).map(String.init)
        guard segments.count == 2 else { return nil }
        let owner = segments[0]
        let repo = segments[1]
        let allowed = CharacterSet(charactersIn: "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789-_.")
        guard !owner.isEmpty, !repo.isEmpty,
              owner != ".", owner != "..", repo != ".", repo != "..",
              owner.unicodeScalars.allSatisfy({ allowed.contains($0) }),
              repo.unicodeScalars.allSatisfy({ allowed.contains($0) }) else {
            return nil
        }
        return (owner, repo)
    }

    private static let strictPathSegmentAllowed: CharacterSet = {
        var cs = CharacterSet.urlPathAllowed
        cs.remove(charactersIn: "/\\?#")
        return cs
    }()

    private func makeGitHubRequest(pathComponents: [String], queryItems: [URLQueryItem] = [], method: String = "GET") throws -> URLRequest {
        var comps = URLComponents()
        comps.scheme = "https"
        comps.host = "api.github.com"

        var encodedSegments: [String] = []
        for seg in pathComponents {
            let unescaped = (seg.removingPercentEncoding ?? seg).trimmingCharacters(in: .whitespacesAndNewlines)
            if unescaped.isEmpty { continue }
            if unescaped == "." || unescaped == ".." || unescaped.contains("/") || unescaped.contains("\\") || unescaped.contains("\0") {
                throw GitHubAPIError.invalidPayload
            }
            guard let enc = unescaped.addingPercentEncoding(withAllowedCharacters: Self.strictPathSegmentAllowed) else {
                throw GitHubAPIError.invalidPayload
            }
            encodedSegments.append(enc)
        }

        comps.percentEncodedPath = "/" + encodedSegments.joined(separator: "/")
        if !queryItems.isEmpty {
            comps.queryItems = queryItems
            // `+` is legal in a query yet GitHub decodes it as a space (breaks `language:"C++"`).
            comps.percentEncodedQuery = comps.percentEncodedQuery?.replacingOccurrences(of: "+", with: "%2B")
        }
        guard let url = comps.url, url.host?.lowercased() == "api.github.com" else {
            throw GitHubAPIError.invalidPayload
        }
        var req = URLRequest(url: url)
        req.httpMethod = method
        req.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        req.setValue("2022-11-28", forHTTPHeaderField: "X-GitHub-Api-Version")
        req.setValue("GitBook-iOS-Discovery/1.1", forHTTPHeaderField: "User-Agent")
        if let key = Self.activeAccessKey() {
            req.setValue("Bearer \(key)", forHTTPHeaderField: "Authorization")
        }
        return req
    }

    nonisolated static func describe(_ error: URLError) -> String {
        switch error.code {
        case .notConnectedToInternet: return "当前未连接网络"
        case .timedOut: return "请求超时，请检查网络或代理"
        case .cannotFindHost, .dnsLookupFailed: return "无法解析 GitHub 域名（可能需要代理）"
        case .cannotConnectToHost: return "无法连接到 GitHub 服务器"
        case .secureConnectionFailed, .serverCertificateUntrusted: return "安全连接失败"
        case .networkConnectionLost: return "网络连接中断"
        default: return error.localizedDescription
        }
    }

    private func perform(_ request: URLRequest) async throws -> Data {
        let result: (Data, URLResponse)
        do {
            result = try await session.data(for: request)
        } catch let urlError as URLError {
            if urlError.code == .cancelled { throw CancellationError() }
            throw GitHubAPIError.offline(Self.describe(urlError))
        }
        guard let http = result.1 as? HTTPURLResponse else {
            throw GitHubAPIError.invalidPayload
        }
        recordRateHeaders(http)
        switch http.statusCode {
        case 200...299:
            return result.0
        case 403, 429:
            let remaining = http.value(forHTTPHeaderField: "X-RateLimit-Remaining")
            let reset = Double(http.value(forHTTPHeaderField: "X-RateLimit-Reset") ?? "")
            let retryAfter = Double(http.value(forHTTPHeaderField: "Retry-After") ?? "")
            if http.statusCode == 429 || remaining == "0" || retryAfter != nil {
                var resetAt: Date? = reset.map { Date(timeIntervalSince1970: $0) }
                if let retryAfter { resetAt = Date().addingTimeInterval(retryAfter) }
                throw GitHubAPIError.rateLimited(resetAt: resetAt)
            }
            throw GitHubAPIError.httpError(statusCode: 403)
        default:
            throw GitHubAPIError.httpError(statusCode: http.statusCode)
        }
    }

    private func recordRateHeaders(_ http: HTTPURLResponse) {
        let resource = (http.value(forHTTPHeaderField: "X-RateLimit-Resource") ?? "core").lowercased()
        let remaining = Int(http.value(forHTTPHeaderField: "X-RateLimit-Remaining") ?? "")
        let limit = Int(http.value(forHTTPHeaderField: "X-RateLimit-Limit") ?? "")
        let reset = Double(http.value(forHTTPHeaderField: "X-RateLimit-Reset") ?? "").map { Date(timeIntervalSince1970: $0) }
        if resource == "search" {
            searchRemaining = remaining ?? searchRemaining
            searchLimit = limit ?? searchLimit
            searchResetAt = reset ?? searchResetAt
        } else if resource == "core" {
            coreRemaining = remaining ?? coreRemaining
            coreLimit = limit ?? coreLimit
            lastRateLimitRemaining = remaining ?? lastRateLimitRemaining
        }
    }

    private func decode<T: Decodable>(_ type: T.Type, from data: Data) throws -> T {
        do {
            return try JSONDecoder().decode(type, from: data)
        } catch {
            throw GitHubAPIError.invalidPayload
        }
    }

    /// Search API allows 10 (anonymous) / 30 (authenticated) requests per minute:
    /// Wait briefly only if reset is within 5 seconds; otherwise throw immediately so UI never stalls and can fall back to zero-quota trending.
    private func awaitSearchQuota() async throws {
        guard let remaining = searchRemaining, remaining <= 0, let resetAt = searchResetAt else { return }
        let wait = resetAt.timeIntervalSinceNow + 0.5
        if wait <= 0 {
            searchRemaining = nil
            return
        }
        if wait > 5.0 {
            throw GitHubAPIError.rateLimited(resetAt: resetAt)
        }
        try await Task.sleep(nanoseconds: UInt64(wait * 1_000_000_000))
        searchRemaining = nil
    }

    // MARK: - Search (Paginated)

    private struct GHSearchResponse: Decodable {
        let total_count: Int?
        let items: [GHRepoDTO]
    }

    func searchRepositories(query: String, sort: String?, page: Int, perPage: Int = 30) async throws -> GitHubSearchPage {
        try await awaitSearchQuota()
        var items: [URLQueryItem] = [
            URLQueryItem(name: "q", value: query),
            URLQueryItem(name: "per_page", value: "\(min(100, max(1, perPage)))"),
            URLQueryItem(name: "page", value: "\(max(1, page))")
        ]
        if let sort, !sort.isEmpty {
            items.append(URLQueryItem(name: "sort", value: sort))
            items.append(URLQueryItem(name: "order", value: "desc"))
        }
        let request = try makeGitHubRequest(pathComponents: ["search", "repositories"], queryItems: items)
        let data = try await perform(request)
        let decoded = try decode(GHSearchResponse.self, from: data)
        let projects = decoded.items.map { Self.mapRepo($0) }
        return GitHubSearchPage(items: projects, totalCount: decoded.total_count ?? projects.count)
    }

    func fetchSingleRepository(owner: String, repo: String) async throws -> RepoProject {
        guard Self.parseOwnerAndRepo(from: "\(owner)/\(repo)") != nil else {
            throw GitHubAPIError.invalidRepositorySlug
        }
        let req = try makeGitHubRequest(pathComponents: ["repos", owner, repo])
        let data = try await perform(req)
        return Self.mapRepo(try decode(GHRepoDTO.self, from: data))
    }

    // MARK: - Account (Optional)

    func verifyAuthenticatedUser() async throws -> GitHubUserProfile {
        guard Self.activeAccessKey() != nil else { throw GitHubAPIError.missingIdentity }
        let req = try makeGitHubRequest(pathComponents: ["user"])
        let data = try await perform(req)
        return try decode(GitHubUserProfile.self, from: data)
    }

    func fetchStarredRepositories(username: String?, maxPages: Int = 5) async throws -> [RepoProject] {
        let components: [String]
        if let username, !username.isEmpty {
            let allowed = CharacterSet(charactersIn: "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789-")
            guard username.unicodeScalars.allSatisfy({ allowed.contains($0) }) else {
                throw GitHubAPIError.invalidPayload
            }
            components = ["users", username, "starred"]
        } else if Self.activeAccessKey() != nil {
            components = ["user", "starred"]
        } else {
            throw GitHubAPIError.missingIdentity
        }

        var collected: [RepoProject] = []
        var page = 1
        while page <= maxPages {
            let req = try makeGitHubRequest(
                pathComponents: components,
                queryItems: [
                    URLQueryItem(name: "per_page", value: "100"),
                    URLQueryItem(name: "page", value: "\(page)")
                ]
            )
            let data = try await perform(req)
            let dtos = try decode([GHRepoDTO].self, from: data)
            collected.append(contentsOf: dtos.map { Self.mapRepo($0) })
            if dtos.count < 100 { break }
            page += 1
        }
        return collected
    }

    func pushAuthenticatedStarState(owner: String, repo: String, shouldStar: Bool) async -> Bool {
        guard Self.activeAccessKey() != nil,
              Self.parseOwnerAndRepo(from: "\(owner)/\(repo)") != nil,
              let req = try? makeGitHubRequest(
                pathComponents: ["user", "starred", owner, repo],
                method: shouldStar ? "PUT" : "DELETE"
              ) else {
            return false
        }
        var mutReq = req
        if shouldStar {
            mutReq.setValue("0", forHTTPHeaderField: "Content-Length")
        }
        return (try? await perform(mutReq)) != nil
    }

    // MARK: - Live Directory Tree & Source File Reader

    private struct GHContentDTO: Decodable {
        let name: String
        let path: String
        let type: String
        let size: Int?
        let download_url: String?
        let content: String?
        let encoding: String?
    }

    private static func refQuery(_ branch: String, name: String = "ref") -> [URLQueryItem] {
        let trimmed = branch.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty, trimmed != "HEAD" else { return [] }
        return [URLQueryItem(name: name, value: trimmed)]
    }

    func fetchDirectoryContents(owner: String, repo: String, branch: String, subPath: String) async throws -> [RepoFileNode] {
        let cacheKey = "\(owner.lowercased())/\(repo.lowercased())@\(branch):\(subPath)"
        if let cached = directoryCache[cacheKey] {
            return cached
        }
        var components = ["repos", owner, repo, "contents"]
        if !subPath.isEmpty {
            let subSegments = subPath.split(separator: "/").map(String.init)
            if subSegments.contains("..") {
                throw GitHubAPIError.invalidPayload
            }
            components.append(contentsOf: subSegments)
        }
        let req = try makeGitHubRequest(pathComponents: components, queryItems: Self.refQuery(branch))
        let data = try await perform(req)
        let items = try decode([GHContentDTO].self, from: data)
        let nodes = items.map { item in
            RepoFileNode(
                name: item.name,
                path: item.path,
                isDirectory: item.type == "dir",
                sizeBytes: item.size ?? 0,
                downloadURL: item.download_url,
                inlineContent: nil,
                children: nil
            )
        }
        .sorted { lhs, rhs in
            if lhs.isDirectory != rhs.isDirectory {
                return lhs.isDirectory && !rhs.isDirectory
            }
            return lhs.name.localizedStandardCompare(rhs.name) == .orderedAscending
        }
        directoryCache[cacheKey] = nodes
        return nodes
    }

    func fetchSourceFileContent(owner: String, repo: String, branch: String, filePath: String) async throws -> String {
        let cacheKey = "\(owner.lowercased())/\(repo.lowercased())@\(branch):file:\(filePath)"
        if let cached = fileTextCache[cacheKey] {
            return cached
        }
        let subSegments = filePath.split(separator: "/").map(String.init)
        guard !subSegments.isEmpty, !subSegments.contains(".."), !subSegments.contains(".") else {
            throw GitHubAPIError.invalidPayload
        }

        // 1. Try raw.githubusercontent.com first (ZERO GitHub API quota — works even when Core API is rate-limited!)
        let refSegment = (branch.trimmingCharacters(in: .whitespaces).isEmpty || branch == "HEAD") ? "HEAD" : branch
        if let encodedRef = refSegment.addingPercentEncoding(withAllowedCharacters: Self.strictPathSegmentAllowed) {
            let encodedPath = subSegments.compactMap { $0.addingPercentEncoding(withAllowedCharacters: Self.strictPathSegmentAllowed) }.joined(separator: "/")
            let rawURLString = "https://raw.githubusercontent.com/\(owner)/\(repo)/\(encodedRef)/\(encodedPath)"
            if let rawURL = URL(string: rawURLString), rawURL.scheme == "https" {
                var rawReq = URLRequest(url: rawURL)
                rawReq.timeoutInterval = 10
                rawReq.setValue("GitBook-iOS-Discovery/1.1", forHTTPHeaderField: "User-Agent")
                if let (rawData, resp) = try? await session.data(for: rawReq),
                   let http = resp as? HTTPURLResponse,
                   (200...299).contains(http.statusCode) {
                    if rawData.prefix(512).contains(0) {
                        return "// [二进制文件（\(GBFormatters.formatBytes(rawData.count))），不支持纯文本预览]"
                    }
                    let text = String(decoding: rawData.prefix(200_000), as: UTF8.self)
                    let capped = text.count > 60_000 ? String(text.prefix(60_000)) + "\n\n// ... 已截断超大文件尾部以保证流畅阅读 ..." : text
                    fileTextCache[cacheKey] = capped
                    return capped
                }
            }
        }

        // 2. Fallback to GitHub Contents API (supports private repos with PAT & custom refs)
        let req = try makeGitHubRequest(
            pathComponents: ["repos", owner, repo, "contents"] + subSegments,
            queryItems: Self.refQuery(branch)
        )
        let data = try await perform(req)
        let dto = try decode(GHContentDTO.self, from: data)
        if let b64 = dto.content, dto.encoding == "base64" {
            let cleanB64 = b64.replacingOccurrences(of: "\n", with: "").replacingOccurrences(of: "\r", with: "")
            if let rawData = Data(base64Encoded: cleanB64) {
                if rawData.prefix(512).contains(0) {
                    return "// [二进制文件（\(GBFormatters.formatBytes(rawData.count))），不支持纯文本预览]"
                }
                let text = String(decoding: rawData, as: UTF8.self)
                let capped = text.count > 60_000 ? String(text.prefix(60_000)) + "\n\n// ... 已截断超大文件尾部以保证流畅阅读 ..." : text
                fileTextCache[cacheKey] = capped
                return capped
            }
        }
        if dto.content == nil || dto.content?.isEmpty == true {
            return "// 文件过大（\(GBFormatters.formatBytes(dto.size ?? 0))），请点击右上角在 GitHub 查看完整内容"
        }
        throw GitHubAPIError.invalidPayload
    }

    // MARK: - README (raw.githubusercontent.com first: zero API quota)

    nonisolated private static func capMarkdown(_ text: String) -> String {
        guard text.count > 120_000 else { return text }
        return String(text.prefix(120_000)) + "\n\n*（README 内容较长，完整内容可点击右上角在 GitHub 查看）*"
    }

    private func fetchPlainText(_ urlString: String) async throws -> String {
        guard let url = URL(string: urlString), url.scheme == "https" else {
            throw GitHubAPIError.invalidPayload
        }
        var req = URLRequest(url: url)
        req.timeoutInterval = 10
        req.setValue("GitBook-iOS-Discovery/1.1", forHTTPHeaderField: "User-Agent")
        let result: (Data, URLResponse)
        do {
            result = try await session.data(for: req)
        } catch let urlError as URLError {
            if urlError.code == .cancelled { throw CancellationError() }
            throw GitHubAPIError.offline(Self.describe(urlError))
        }
        guard let http = result.1 as? HTTPURLResponse else { throw GitHubAPIError.invalidPayload }
        guard (200...299).contains(http.statusCode) else {
            throw GitHubAPIError.httpError(statusCode: http.statusCode)
        }
        let data = result.0.prefix(700_000)
        return String(decoding: data, as: UTF8.self)
    }

    /// Fast lightweight README head fetch (max 24 KB, 2 filenames max) for card cover screenshot extraction.
    func fetchReadmeHeadForMedia(owner: String, repo: String) async -> ReadmeDocument? {
        guard Self.parseOwnerAndRepo(from: "\(owner)/\(repo)") != nil else { return nil }
        let key = "\(owner.lowercased())/\(repo.lowercased())"
        if let hit = readmeCache[key] { return hit }

        let rawBase = "https://raw.githubusercontent.com/\(owner)/\(repo)/HEAD/"
        for name in ["README.md", "readme.md"] {
            guard let url = URL(string: rawBase + name), url.scheme == "https" else { continue }
            var req = URLRequest(url: url)
            req.timeoutInterval = 6
            req.setValue("GitBook-iOS-Discovery/1.3", forHTTPHeaderField: "User-Agent")
            req.setValue("bytes=0-24575", forHTTPHeaderField: "Range")
            if let (data, resp) = try? await session.data(for: req),
               let http = resp as? HTTPURLResponse,
               (200...299).contains(http.statusCode),
               !data.isEmpty {
                let text = String(decoding: data.prefix(24_576), as: UTF8.self)
                return ReadmeDocument(markdown: text, baseURL: rawBase)
            }
        }
        return nil
    }

    func fetchReadme(owner: String, repo: String, allowAPIFallback: Bool = true) async throws -> ReadmeDocument {
        guard Self.parseOwnerAndRepo(from: "\(owner)/\(repo)") != nil else {
            throw GitHubAPIError.invalidRepositorySlug
        }
        let key = "\(owner.lowercased())/\(repo.lowercased())"
        if let hit = readmeCache[key] { return hit }

        let rawBase = "https://raw.githubusercontent.com/\(owner)/\(repo)/HEAD/"
        var rawHostReachable = true
        for name in ["README.md", "readme.md", "Readme.md", "README.markdown", "README"] {
            do {
                let text = try await fetchPlainText(rawBase + name)
                let doc = ReadmeDocument(markdown: Self.capMarkdown(text), baseURL: rawBase)
                readmeCache[key] = doc
                return doc
            } catch let apiError as GitHubAPIError {
                if case .offline = apiError {
                    rawHostReachable = false
                    break
                }
            }
        }

        if !rawHostReachable {
            let cdnBase = "https://cdn.jsdelivr.net/gh/\(owner)/\(repo)/"
            for name in ["README.md", "readme.md"] {
                if let text = try? await fetchPlainText(cdnBase + name) {
                    let doc = ReadmeDocument(markdown: Self.capMarkdown(text), baseURL: cdnBase)
                    readmeCache[key] = doc
                    return doc
                }
            }
        }

        guard allowAPIFallback else { throw GitHubAPIError.httpError(statusCode: 404) }
        let req = try makeGitHubRequest(pathComponents: ["repos", owner, repo, "readme"])
        let data = try await perform(req)
        let dto = try decode(GHContentDTO.self, from: data)
        guard let b64 = dto.content, dto.encoding == "base64",
              let raw = Data(base64Encoded: b64.replacingOccurrences(of: "\n", with: "").replacingOccurrences(of: "\r", with: "")) else {
            throw GitHubAPIError.invalidPayload
        }
        let directory = (dto.path as NSString).deletingLastPathComponent
        let base = directory.isEmpty ? rawBase : rawBase + directory + "/"
        let doc = ReadmeDocument(markdown: Self.capMarkdown(String(decoding: raw, as: UTF8.self)), baseURL: base)
        readmeCache[key] = doc
        return doc
    }

    func fetchReadmeMarkdown(owner: String, repo: String) async throws -> String {
        try await fetchReadme(owner: owner, repo: repo).markdown
    }

    // MARK: - Activity: Commits, Releases & Issues

    private struct GHCommitEntryDTO: Decodable {
        struct CommitInner: Decodable {
            struct AuthorInner: Decodable {
                let name: String?
                let date: String?
            }
            let message: String
            let author: AuthorInner?
        }
        let sha: String
        let commit: CommitInner
    }

    func fetchRecentCommits(owner: String, repo: String, branch: String) async throws -> [RepoCommitEvent] {
        let key = "\(owner.lowercased())/\(repo.lowercased())@\(branch)"
        if let hit = commitCache[key] { return hit }
        let req = try makeGitHubRequest(
            pathComponents: ["repos", owner, repo, "commits"],
            queryItems: Self.refQuery(branch, name: "sha") + [URLQueryItem(name: "per_page", value: "20")]
        )
        let data = try await perform(req)
        let list = try decode([GHCommitEntryDTO].self, from: data)
        let events = list.map { item -> RepoCommitEvent in
            let firstLine = item.commit.message.components(separatedBy: .newlines).first ?? item.commit.message
            let iso = item.commit.author?.date ?? ""
            let dateStr = GBFormatters.relativeTime(fromISO: iso) ?? (iso.isEmpty ? "近期" : GBFormatters.formatISODate(iso))
            return RepoCommitEvent(
                id: item.sha,
                shaShort: String(item.sha.prefix(7)),
                message: firstLine,
                author: item.commit.author?.name ?? owner,
                dateText: dateStr,
                tagBadge: nil
            )
        }
        commitCache[key] = events
        return events
    }

    func fetchReleases(owner: String, repo: String) async throws -> [GitHubReleaseItem] {
        let req = try makeGitHubRequest(
            pathComponents: ["repos", owner, repo, "releases"],
            queryItems: [URLQueryItem(name: "per_page", value: "15")]
        )
        let data = try await perform(req)
        return try decode([GitHubReleaseItem].self, from: data)
    }

    func fetchOpenIssues(owner: String, repo: String) async throws -> [GitHubIssueItem] {
        let req = try makeGitHubRequest(
            pathComponents: ["repos", owner, repo, "issues"],
            queryItems: [
                URLQueryItem(name: "state", value: "open"),
                URLQueryItem(name: "sort", value: "updated"),
                URLQueryItem(name: "per_page", value: "30")
            ]
        )
        let data = try await perform(req)
        return try decode([GitHubIssueItem].self, from: data).filter { $0.pull_request == nil }
    }

    // MARK: - DTO Mapping

    nonisolated static func mapRepo(_ dto: GHRepoDTO) -> RepoProject {
        var license = dto.license?.spdx_id ?? dto.license?.name ?? ""
        if license == "NOASSERTION" { license = "Other" }
        return RepoProject.makeLive(
            owner: dto.owner.login,
            name: dto.name,
            description: dto.description ?? "",
            stars: dto.stargazers_count,
            forks: dto.forks_count,
            language: dto.language ?? "",
            license: license,
            defaultBranch: dto.default_branch ?? "",
            topics: dto.topics ?? [],
            avatarURL: dto.owner.avatar_url,
            homepage: dto.homepage,
            openIssues: dto.open_issues_count,
            pushedAt: dto.pushed_at,
            updatedAt: dto.updated_at
        )
    }

    nonisolated static func inferChannels(language: String, topics: [String], description: String) -> [DiscoveryChannel] {
        let bag = ([language] + topics + [description]).joined(separator: " ").lowercased()
        var out: [DiscoveryChannel] = [.recommended]
        func add(_ channel: DiscoveryChannel, _ keywords: [String]) {
            if !out.contains(channel), keywords.contains(where: { bag.contains($0) }) {
                out.append(channel)
            }
        }
        add(.ai, ["llm", "gpt", "diffusion", "machine-learning", "agent", "neural", " ai ", "ai-"])
        add(.apple, ["swift", "macos", "ios", "apple", "xcode"])
        add(.design, ["design", "figma", "canvas", "svg", "icon", "whiteboard"])
        add(.media, ["video", "audio", "media", "player", "music", "ffmpeg"])
        add(.hardware, ["firmware", "embedded", "hardware", "esp32", "arduino", "iot"])
        add(.terminal, ["cli", "terminal", "shell", "tui", "command-line"])
        add(.selfHosted, ["self-hosted", "selfhosted", "docker", "homelab", "nas"])
        add(.productivity, ["productivity", "note", "markdown", "workflow", "automation"])
        if !out.contains(.dev) { out.append(.dev) }
        return out
    }
}

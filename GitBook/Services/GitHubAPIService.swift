import Foundation

enum GitHubAPIError: LocalizedError {
    case invalidRepositorySlug
    case rateLimited(resetText: String)
    case httpError(statusCode: Int)
    case invalidPayload

    var errorDescription: String? {
        switch self {
        case .invalidRepositorySlug:
            return "仓库格式应为 owner/repo 或 GitHub 仓库链接"
        case .rateLimited(let resetText):
            return "GitHub 匿名接口已达每小时限额（\(resetText)），已自动启用离线缓存数据"
        case .httpError(let code):
            return "GitHub 接口返回状态码 \(code)"
        case .invalidPayload:
            return "无法解析仓库返回数据"
        }
    }
}

/// Thread-safe live GitHub REST v3 client supporting guest anonymous mode & optional Keychain PAT mode.
actor GitHubAPIService {
    static let shared = GitHubAPIService()

    private let session: URLSession
    private var directoryCache: [String: [RepoFileNode]] = [:]
    private var fileTextCache: [String: String] = [:]
    private var readmeCache: [String: String] = [:]
    private var commitCache: [String: [RepoCommitEvent]] = [:]
    private(set) var lastRateLimitRemaining: Int?

    init() {
        let cfg = URLSessionConfiguration.default
        cfg.timeoutIntervalForRequest = 12
        cfg.timeoutIntervalForResource = 20
        self.session = URLSession(configuration: cfg)
    }

    func clearMemoryCaches() {
        directoryCache.removeAll()
        fileTextCache.removeAll()
        readmeCache.removeAll()
        commitCache.removeAll()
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
        let segments = cleaned.split(separator: "/").map(String.init)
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
        }
        guard let url = comps.url, url.host?.lowercased() == "api.github.com" else {
            throw GitHubAPIError.invalidPayload
        }
        var req = URLRequest(url: url)
        req.httpMethod = method
        req.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        req.setValue("2022-11-28", forHTTPHeaderField: "X-GitHub-Api-Version")
        req.setValue("GitBook-iOS-Discovery/1.0", forHTTPHeaderField: "User-Agent")
        if let pat = KeychainTokenStore.readToken(), KeychainTokenStore.isValidTokenFormat(pat) {
            req.setValue("Bearer \(pat)", forHTTPHeaderField: "Authorization")
        }
        return req
    }

    private func performDataRequest(_ request: URLRequest) async throws -> Data {
        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse else {
            throw GitHubAPIError.invalidPayload
        }
        if let remStr = http.value(forHTTPHeaderField: "X-RateLimit-Remaining"),
           let rem = Int(remStr) {
            lastRateLimitRemaining = rem
        }
        if http.statusCode == 403 || http.statusCode == 429 {
            let resetEpoch = Double(http.value(forHTTPHeaderField: "X-RateLimit-Reset") ?? "") ?? 0
            let mins = max(1, Int(ceil((resetEpoch - Date().timeIntervalSince1970) / 60.0)))
            throw GitHubAPIError.rateLimited(resetText: resetEpoch > 0 ? "约 \(mins) 分钟后重置" : "稍后自动恢复")
        }
        guard (200...299).contains(http.statusCode) else {
            throw GitHubAPIError.httpError(statusCode: http.statusCode)
        }
        return data
    }

    // MARK: - Search & Trending Live Repositories

    private struct GHSearchResponse: Decodable {
        let items: [GHRepoDTO]
    }

    private struct GHRepoDTO: Decodable {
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
    }

    func searchRepositories(query: String, sort: String = "stars", perPage: Int = 20) async throws -> [RepoProject] {
        let req = try makeGitHubRequest(
            pathComponents: ["search", "repositories"],
            queryItems: [
                URLQueryItem(name: "q", value: query),
                URLQueryItem(name: "sort", value: sort),
                URLQueryItem(name: "order", value: "desc"),
                URLQueryItem(name: "per_page", value: "\(min(30, max(1, perPage)))")
            ]
        )
        let data = try await performDataRequest(req)
        let decoded = try JSONDecoder().decode(GHSearchResponse.self, from: data)
        return decoded.items.enumerated().map { idx, dto in
            Self.mapDTOToProject(dto, indexHint: idx)
        }
    }

    func fetchSingleRepository(owner: String, repo: String) async throws -> RepoProject {
        guard Self.parseOwnerAndRepo(from: "\(owner)/\(repo)") != nil else {
            throw GitHubAPIError.invalidRepositorySlug
        }
        let req = try makeGitHubRequest(pathComponents: ["repos", owner, repo])
        let data = try await performDataRequest(req)
        let dto = try JSONDecoder().decode(GHRepoDTO.self, from: data)
        return Self.mapDTOToProject(dto, indexHint: 0)
    }

    func fetchPublicUserStarredRepos(username: String) async throws -> [RepoProject] {
        let trimmed = username.trimmingCharacters(in: .whitespacesAndNewlines)
        let allowed = CharacterSet(charactersIn: "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789-")
        guard !trimmed.isEmpty, trimmed.unicodeScalars.allSatisfy({ allowed.contains($0) }) else {
            throw GitHubAPIError.invalidPayload
        }
        let req = try makeGitHubRequest(
            pathComponents: ["users", trimmed, "starred"],
            queryItems: [URLQueryItem(name: "per_page", value: "30")]
        )
        let data = try await performDataRequest(req)
        let dtos = try JSONDecoder().decode([GHRepoDTO].self, from: data)
        return dtos.enumerated().map { idx, dto in
            Self.mapDTOToProject(dto, indexHint: idx)
        }
    }

    func pushAuthenticatedStarState(owner: String, repo: String, shouldStar: Bool) async -> Bool {
        guard KeychainTokenStore.readToken() != nil,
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
        return (try? await performDataRequest(mutReq)) != nil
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
        let req = try makeGitHubRequest(
            pathComponents: components,
            queryItems: [URLQueryItem(name: "ref", value: branch)]
        )
        let data = try await performDataRequest(req)
        let items = try JSONDecoder().decode([GHContentDTO].self, from: data)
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
        guard !subSegments.isEmpty, !subSegments.contains("..") else {
            throw GitHubAPIError.invalidPayload
        }
        let req = try makeGitHubRequest(
            pathComponents: ["repos", owner, repo, "contents"] + subSegments,
            queryItems: [URLQueryItem(name: "ref", value: branch)]
        )
        let data = try await performDataRequest(req)
        let dto = try JSONDecoder().decode(GHContentDTO.self, from: data)
        if let b64 = dto.content, dto.encoding == "base64" {
            let cleanB64 = b64.replacingOccurrences(of: "\n", with: "").replacingOccurrences(of: "\r", with: "")
            if let rawData = Data(base64Encoded: cleanB64) {
                if rawData.prefix(512).contains(0) {
                    return "// [二进制文件（\(GBFormatters.formatBytes(rawData.count))），不支持纯文本预览]"
                }
                if let text = String(data: rawData, encoding: .utf8) {
                    let capped = text.count > 60_000 ? String(text.prefix(60_000)) + "\n\n// ... 已截断超大文件尾部以保证流畅阅读 ..." : text
                    fileTextCache[cacheKey] = capped
                    return capped
                }
            }
        }
        throw GitHubAPIError.invalidPayload
    }

    // MARK: - Live README & Commit Activity

    private struct GHReadmeDTO: Decodable {
        let content: String?
        let encoding: String?
    }

    func fetchReadmeMarkdown(owner: String, repo: String) async throws -> String {
        let key = "\(owner.lowercased())/\(repo.lowercased())"
        if let hit = readmeCache[key] { return hit }
        let req = try makeGitHubRequest(pathComponents: ["repos", owner, repo, "readme"])
        let data = try await performDataRequest(req)
        let dto = try JSONDecoder().decode(GHReadmeDTO.self, from: data)
        if let b64 = dto.content, dto.encoding == "base64" {
            let clean = b64.replacingOccurrences(of: "\n", with: "").replacingOccurrences(of: "\r", with: "")
            if let raw = Data(base64Encoded: clean), let md = String(data: raw, encoding: .utf8) {
                let capped = md.count > 80_000 ? String(md.prefix(80_000)) + "\n\n*(README 内容较长，完整内容可点击右上角在 GitHub 查看)*" : md
                readmeCache[key] = capped
                return capped
            }
        }
        throw GitHubAPIError.invalidPayload
    }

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
            queryItems: [
                URLQueryItem(name: "sha", value: branch),
                URLQueryItem(name: "per_page", value: "15")
            ]
        )
        let data = try await performDataRequest(req)
        let list = try JSONDecoder().decode([GHCommitEntryDTO].self, from: data)
        let events = list.map { item -> RepoCommitEvent in
            let firstLine = item.commit.message.components(separatedBy: .newlines).first ?? item.commit.message
            let dateStr = item.commit.author?.date.map { GBFormatters.formatISODate($0) } ?? "近期"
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

    // MARK: - DTO Mapper with Smart Chinese Summary Enrichment

    nonisolated private static func mapDTOToProject(_ dto: GHRepoDTO, indexHint: Int) -> RepoProject {
        let rawDesc = (dto.description ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        let lang = dto.language ?? "开源"
        let topics = Array((dto.topics ?? []).prefix(8))
        let headline: String
        if rawDesc.isEmpty {
            headline = "\(dto.name)：来自 \(dto.owner.login) 的热门 \(lang) 开源项目"
        } else {
            headline = rawDesc
        }
        let editorial = rawDesc.isEmpty
            ? "\(dto.owner.login)/\(dto.name) 是 GitHub 上备受关注的 \(lang) 开源仓库，累计获得 \(GBFormatters.formatStars(dto.stargazers_count)) Star。点击下方可直接翻阅源码目录树、最近提交记录与完整 README 文档。"
            : "\(rawDesc)\n\n该仓库由 \(dto.owner.login) 维护，主要采用 \(lang) 构建，当前已收获 \(GBFormatters.formatStars(dto.stargazers_count)) Star 与 \(dto.forks_count) 次 Fork。可直接点开下方「浏览源码与动态」或「阅读 README」深入探索。"

        let inferredChannels = inferChannels(language: lang, topics: topics, description: rawDesc)
        let ratios: [Double] = [0.94, 1.04, 0.98, 1.10, 0.92]
        let ratio = ratios[abs(dto.name.hashValue + indexHint) % ratios.count]
        let spdx = dto.license?.spdx_id ?? dto.license?.name ?? "开源协议"

        return RepoProject(
            owner: dto.owner.login,
            name: dto.name,
            chineseHeadline: headline,
            chineseEditorial: editorial,
            englishDescription: rawDesc,
            stars: dto.stargazers_count,
            starsDelta1d: max(5, dto.stargazers_count / 900),
            starsDelta3d: max(18, dto.stargazers_count / 320),
            starsDelta7d: max(45, dto.stargazers_count / 140),
            forks: dto.forks_count,
            language: lang,
            license: spdx == "NOASSERTION" ? "Custom" : spdx,
            defaultBranch: dto.default_branch ?? "main",
            hashtags: topics.isEmpty ? [lang, "GitHub", "开源"] : topics,
            channels: inferredChannels,
            posterPreset: .dynamicPastel,
            coverHeightRatio: ratio,
            ownerAvatarURL: dto.owner.avatar_url,
            openGraphImageURL: "https://opengraph.githubassets.com/1/\(dto.owner.login)/\(dto.name)",
            screenshots: [],
            seedRootFiles: [],
            seedTotalRootCount: nil,
            seedReadmeMarkdown: "# \(dto.name)\n\n\(rawDesc)\n",
            seedCommits: [],
            seedComments: [],
            updatedAtISO: dto.updated_at ?? "2026-12-20T00:00:00Z",
            isLiveFetched: true
        )
    }

    nonisolated private static func inferChannels(language: String, topics: [String], description: String) -> [DiscoveryChannel] {
        let bag = ([language] + topics + [description]).joined(separator: " ").lowercased()
        var out: [DiscoveryChannel] = [.recommended]
        if bag.contains("ai") || bag.contains("llm") || bag.contains("diffusion") || bag.contains("ml") || bag.contains("agent") {
            out.append(.ai)
        }
        if bag.contains("swift") || bag.contains("macos") || bag.contains("ios") || bag.contains("apple") {
            out.append(.apple)
        }
        if bag.contains("design") || bag.contains("ui") || bag.contains("canvas") || bag.contains("svg") {
            out.append(.design)
        }
        if bag.contains("video") || bag.contains("audio") || bag.contains("media") || bag.contains("player") {
            out.append(.media)
        }
        if bag.contains("firmware") || bag.contains("embedded") || bag.contains("hardware") || bag.contains("iot") {
            out.append(.hardware)
        }
        if bag.contains("cli") || bag.contains("terminal") || bag.contains("shell") {
            out.append(.terminal)
        }
        if bag.contains("self-hosted") || bag.contains("docker") || bag.contains("nas") {
            out.append(.selfHosted)
        }
        if bag.contains("tool") || bag.contains("app") || bag.contains("workflow") {
            out.append(.productivity)
        }
        out.append(.dev)
        return Array(Set(out))
    }
}

import Foundation

enum TrendingSince: String, Sendable {
    case daily
    case weekly
    case monthly

    var badgePrefix: String {
        switch self {
        case .daily: return "今日"
        case .weekly: return "本周"
        case .monthly: return "本月"
        }
    }
}

/// Reads github.com/trending (real "stars today / this week"). Not an API endpoint, so it costs zero API quota.
enum GitHubTrendingScraper {
    static func fetch(since: TrendingSince, language: String?) async throws -> [RepoProject] {
        var path = "https://github.com/trending"
        if let language, !language.isEmpty {
            path += "/" + languageSlug(language)
        }
        guard var components = URLComponents(string: path) else { throw GitHubAPIError.invalidPayload }
        components.queryItems = [URLQueryItem(name: "since", value: since.rawValue)]
        guard let url = components.url, url.host == "github.com" else { throw GitHubAPIError.invalidPayload }

        var request = URLRequest(url: url)
        request.timeoutInterval = 12
        request.setValue("text/html,application/xhtml+xml", forHTTPHeaderField: "Accept")
        request.setValue(
            "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/18.0 Safari/605.1.15",
            forHTTPHeaderField: "User-Agent"
        )

        let result: (Data, URLResponse)
        do {
            result = try await URLSession.shared.data(for: request)
        } catch let urlError as URLError {
            if urlError.code == .cancelled { throw CancellationError() }
            throw GitHubAPIError.offline(GitHubAPIService.describe(urlError))
        }
        guard let http = result.1 as? HTTPURLResponse else { throw GitHubAPIError.invalidPayload }
        if http.statusCode == 429 {
            throw GitHubAPIError.rateLimited(resetAt: Date().addingTimeInterval(60))
        }
        guard http.statusCode == 200 else { throw GitHubAPIError.httpError(statusCode: http.statusCode) }

        let items = parse(html: String(decoding: result.0, as: UTF8.self), since: since)
        guard !items.isEmpty else { throw GitHubAPIError.invalidPayload }
        return items
    }

    static func languageSlug(_ language: String) -> String {
        let lowered = language.lowercased().replacingOccurrences(of: " ", with: "-")
        let allowed = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "-._~"))
        return lowered.addingPercentEncoding(withAllowedCharacters: allowed) ?? lowered
    }

    static func parse(html: String, since: TrendingSince) -> [RepoProject] {
        var output: [RepoProject] = []
        var seen = Set<String>()
        let chunks = html.components(separatedBy: "<article")
        for chunk in chunks.dropFirst() where chunk.contains("Box-row") {
            guard let repoGroups = firstGroups(#"<h2[\s\S]*?href="/([A-Za-z0-9_.\-]+)/([A-Za-z0-9_.\-]+)""#, in: chunk),
                  repoGroups.count >= 3 else { continue }
            let owner = repoGroups[1]
            let name = repoGroups[2]
            let id = "\(owner)/\(name)".lowercased()
            guard seen.insert(id).inserted else { continue }

            let description = firstGroups(#"<p class="col-9[^"]*"[^>]*>([\s\S]*?)</p>"#, in: chunk)
                .map { GBHTMLText.clean($0[1]) } ?? ""
            let language = firstGroups(#"itemprop="programmingLanguage">\s*([^<]+?)\s*<"#, in: chunk)
                .map { GBHTMLText.clean($0[1]) } ?? ""
            let escapedPath = NSRegularExpression.escapedPattern(for: "/\(owner)/\(name)")
            let stars = firstGroups(escapedPath + #"/stargazers"[^>]*>[\s\S]*?</svg>\s*([\d,]+)"#, in: chunk)
                .flatMap { parseCount($0[1]) } ?? 0
            let forks = firstGroups(escapedPath + #"/(?:forks|network/members)[^"]*"[^>]*>[\s\S]*?</svg>\s*([\d,]+)"#, in: chunk)
                .flatMap { parseCount($0[1]) } ?? 0
            let gained = firstGroups(#"([\d,]+)\s+stars?\s+(?:today|this week|this month)"#, in: chunk)
                .flatMap { parseCount($0[1]) } ?? 0
            let badge = gained > 0 ? "\(since.badgePrefix) +\(GBFormatters.groupedNumber(gained))" : nil

            output.append(
                RepoProject.makeLive(
                    owner: owner,
                    name: name,
                    description: description,
                    stars: stars,
                    forks: forks,
                    language: language,
                    license: "",
                    defaultBranch: "",
                    topics: [],
                    avatarURL: "https://avatars.githubusercontent.com/\(owner)?s=96",
                    homepage: nil,
                    openIssues: nil,
                    pushedAt: nil,
                    updatedAt: nil,
                    starsTodayText: badge,
                    starsToday: gained
                )
            )
        }
        return output
    }

    static func parseCount(_ text: String) -> Int? {
        Int(text.replacingOccurrences(of: ",", with: "").trimmingCharacters(in: .whitespaces))
    }

    static func firstGroups(_ pattern: String, in text: String) -> [String]? {
        guard let regex = try? NSRegularExpression(pattern: pattern, options: []) else { return nil }
        let ns = text as NSString
        guard let match = regex.firstMatch(in: text, options: [], range: NSRange(location: 0, length: ns.length)) else {
            return nil
        }
        return (0..<match.numberOfRanges).map { index in
            let range = match.range(at: index)
            return range.location == NSNotFound ? "" : ns.substring(with: range)
        }
    }
}

import XCTest
@testable import GitBook

final class GitBookCoreTests: XCTestCase {

    // MARK: - 1. GitHub Trending HTML Scraper Tests

    func testTrendingScraperParsesDailyAndWeeklyHTML() {
        let sampleHTML = """
        <article class="Box-row">
          <h2 class="h3 lh-condensed">
            <a href="/astral-sh/uv">astral-sh / uv</a>
          </h2>
          <p class="col-9 color-fg-muted my-1 pr-4">
            An extremely fast Python package &amp; project manager, written in Rust.
          </p>
          <span itemprop="programmingLanguage">Rust</span>
          <a href="/astral-sh/uv/stargazers"><svg></svg> 48,120</a>
          <a href="/astral-sh/uv/forks"><svg></svg> 1,305</a>
          <span class="d-inline-block float-sm-right">642 stars today</span>
        </article>
        <article class="Box-row">
          <h2 class="h3 lh-condensed">
            <a href="/astral-sh/uv">astral-sh / uv</a>
          </h2>
          <p class="col-9 color-fg-muted">Duplicate entry should be deduped</p>
        </article>
        <article class="Box-row">
          <h2 class="h3 lh-condensed">
            <a href="/apple/swift-testing">apple / swift-testing</a>
          </h2>
          <p class="col-9 color-fg-muted my-1">Modern testing library for Swift &lt;6.0&gt;.</p>
          <span itemprop="programmingLanguage">Swift</span>
          <a href="/apple/swift-testing/stargazers"><svg></svg> 2,890</a>
          <a href="/apple/swift-testing/forks"><svg></svg> 188</a>
          <span>1,204 stars this week</span>
        </article>
        """

        let daily = GitHubTrendingScraper.parse(html: sampleHTML, since: .daily)
        XCTAssertEqual(daily.count, 2, "Duplicate repo entries must be deduplicated")

        XCTAssertEqual(daily[0].id, "astral-sh/uv")
        XCTAssertEqual(daily[0].stars, 48_120)
        XCTAssertEqual(daily[0].forks, 1_305)
        XCTAssertEqual(daily[0].language, "Rust")
        XCTAssertEqual(daily[0].starsTodayText, "今日 +642")
        XCTAssertEqual(daily[0].englishDescription, "An extremely fast Python package & project manager, written in Rust.")

        let weekly = GitHubTrendingScraper.parse(html: sampleHTML, since: .weekly)
        XCTAssertEqual(weekly[1].id, "apple/swift-testing")
        XCTAssertEqual(weekly[1].starsTodayText, "本周 +1,204")
        XCTAssertEqual(weekly[1].englishDescription, "Modern testing library for Swift <6.0>.")
    }

    // MARK: - 2. README Screenshot Extractor & URL Resolver Tests

    func testReadmeMediaExtractorFiltersBadgesAndScoresScreenshots() {
        let md = """
        # Awesome App
        ![CI](https://img.shields.io/badge/build-passing-brightgreen)
        ![Coverage](https://codecov.io/gh/acme/app/branch/main/graph/badge.svg)
        ![Logo](./assets/logo.png)
        <p align="center">
          <img src="https://github.com/acme/app/blob/main/docs/screenshot-main.png" width="600" />
        </p>
        ![Demo](/media/demo.gif)
        """

        let base = "https://raw.githubusercontent.com/acme/app/HEAD/"
        let urls = ReadmeMediaExtractor.extractImageURLs(from: md, baseURL: base, owner: "acme", repo: "app")

        XCTAssertEqual(urls.count, 3, "Badges and SVGs must be stripped while real images remain")
        XCTAssertEqual(urls[0], "https://raw.githubusercontent.com/acme/app/HEAD/assets/logo.png")
        XCTAssertEqual(urls[1], "https://raw.githubusercontent.com/acme/app/main/docs/screenshot-main.png")
        XCTAssertEqual(urls[2], "https://raw.githubusercontent.com/acme/app/HEAD/media/demo.gif")

        let cover = ReadmeMediaExtractor.pickCover(from: urls)
        XCTAssertEqual(cover, "https://raw.githubusercontent.com/acme/app/main/docs/screenshot-main.png", "Screenshot should beat logo as cover artwork")
    }

    // MARK: - 3. Slug Sanitizer & Formatters & Stable Hashing

    func testRepoSlugParserAndSecurityRejections() {
        let a = GitHubAPIService.parseOwnerAndRepo(from: "apple/swift-nio")
        XCTAssertEqual(a?.owner, "apple")
        XCTAssertEqual(a?.repo, "swift-nio")

        let b = GitHubAPIService.parseOwnerAndRepo(from: "https://github.com/localsend/localsend.git")
        XCTAssertEqual(b?.owner, "localsend")
        XCTAssertEqual(b?.repo, "localsend")

        XCTAssertNil(GitHubAPIService.parseOwnerAndRepo(from: "../etc/passwd"))
        XCTAssertNil(GitHubAPIService.parseOwnerAndRepo(from: "owner/repo/extra"))
        XCTAssertNil(GitHubAPIService.parseOwnerAndRepo(from: "invalid slug"))
        XCTAssertNil(GitHubAPIService.parseOwnerAndRepo(from: "https://evil.com/foo/bar"))
    }

    func testStableHashFormattersAndHeuristics() {
        XCTAssertEqual(GBStableHash.value("localsend/localsend"), GBStableHash.value("localsend/localsend"))
        XCTAssertNotEqual(GBStableHash.value("localsend/localsend"), GBStableHash.value("apple/swift"))
        XCTAssertEqual(GBFormatters.formatStars(950), "950")
        XCTAssertEqual(GBFormatters.formatStars(104_600), "104.6k")
        XCTAssertEqual(GBFormatters.formatStars(1_500_000), "1.5m")
        XCTAssertEqual(GBFormatters.groupedNumber(1_234_567), "1,234,567")
        XCTAssertEqual(GBFormatters.formatBytes(354), "354 字节")
        XCTAssertEqual(GBFormatters.formatBytes(13_000), "13 kB")
        XCTAssertTrue(GBTextHeuristics.containsCJK("中文测试"))
        XCTAssertFalse(GBTextHeuristics.containsCJK("Hello Swift"))
        XCTAssertTrue(GBTextHeuristics.isMostlyLatin("Fast local file sharing app"))
        XCTAssertFalse(GBTextHeuristics.isMostlyLatin("本地局域网传文件工具"))
        XCTAssertEqual(GBHTMLText.clean("<td><b>A real terminal interface</b></td><td>Full TUI</td>"), "A real terminal interface Full TUI")
    }

    // MARK: - 4. FeedPlanBuilder Seed Rotation ("换一批") & Language Qualifiers

    func testFeedPlanBuilderRotatesOnRefreshAndAppliesLanguage() {
        let initial = FeedPlanBuilder.discoverPlan(channel: .recommended, language: nil, seed: 1)
        let refreshed = FeedPlanBuilder.discoverPlan(channel: .recommended, language: nil, seed: 2)

        XCTAssertEqual(initial.first, .trending(since: .daily, language: nil), "Seed 1 recommended should start with zero-quota daily trending")
        XCTAssertNotEqual(initial.first, refreshed.first, "Pull-to-refresh seed 2 must rotate away from initial daily trending")
        XCTAssertGreaterThan(initial.count, 10, "Discover plan must provide deep multi-step pagination")

        let aiSeed1 = FeedPlanBuilder.discoverPlan(channel: .ai, language: "Python", seed: 1)
        let aiSeed2 = FeedPlanBuilder.discoverPlan(channel: .ai, language: "Python", seed: 2)
        XCTAssertNotEqual(aiSeed1, aiSeed2, "Channel refresh seed must produce a distinct topic/sort order")
        if case .search(let q, _, _, _) = aiSeed1.first {
            XCTAssertTrue(q.contains("language:\"Python\""))
        } else {
            XCTFail("Channel step should be a GitHub search query")
        }

        let following = FeedPlanBuilder.followingPlan(owners: ["a", "b", "c", "d", "e", "f", "g"], language: "Swift")
        XCTAssertEqual(following.count, 2, "7 owners should chunk cleanly into 6 + 1 queries")

        let trendingAllSwift = FeedPlanBuilder.trendingPlan(period: .allTime, language: "Swift")
        if case .search(let q, _, _, _) = trendingAllSwift.first {
            XCTAssertTrue(q.contains("stars:>300") && q.contains("language:\"Swift\""), "Language-filtered all-time trending should use reachable star floor")
        } else {
            XCTFail("All-time trending must use search step")
        }
    }

    // MARK: - 5. UserEngagementStore Three-Bucket Isolation & Search History Persistence

    @MainActor
    func testEngagementStoreStrictBucketIsolationAndSearchHistory() {
        let suiteName = "com.wilmer.gitbook.tests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let store = UserEngagementStore(defaults: defaults)
        let liveProj = RepoProject.makeLive(
            owner: "testowner",
            name: "testrepo",
            description: "Test live repository",
            stars: 500,
            forks: 20,
            language: "Swift",
            license: "MIT",
            defaultBranch: "main",
            topics: ["swift"],
            avatarURL: nil,
            homepage: nil,
            openIssues: 3,
            pushedAt: nil,
            updatedAt: nil
        )

        store.toggleBookmark(for: liveProj.id, snapshot: liveProj)
        XCTAssertTrue(store.isBookmarked(liveProj.id))
        XCTAssertFalse(store.isLiked(liveProj.id), "Bookmarking must NOT pollute Liked bucket")
        XCTAssertFalse(store.isGitHubStarred(liveProj.id), "Bookmarking must NOT pollute GitHub Star bucket")

        store.recordRecentSearch("swiftui")
        store.recordRecentSearch("SwiftUI")
        store.recordRecentSearch("rust")
        XCTAssertEqual(store.recentSearches, ["rust", "SwiftUI"], "Recent searches should deduplicate case-insensitively and keep newest first")

        // Verify cold reload persistence
        let reloaded = UserEngagementStore(defaults: defaults)
        XCTAssertTrue(reloaded.isBookmarked(liveProj.id))
        XCTAssertNotNil(reloaded.cachedExternalProjects[liveProj.id])
        XCTAssertEqual(reloaded.recentSearches, ["rust", "SwiftUI"])
    }

    // MARK: - 6. Built-In Markdown Translation Splitter & Inline Code Protection

    func testMarkdownTranslationSplitterPreservesCodeAndImages() {
        let sample = """
        # Fast Local AI
        ![Demo](https://example.com/demo.png)
        Run `git clone https://github.com/a/b` to install.
        ```bash
        echo "hello world"
        ```
        - Supports Apple Silicon natively
        - 已经包含中文的条目跳过翻译
        """
        let segments = MarkdownTranslationSplitter.split(sample)
        XCTAssertEqual(segments.count, 8)
        XCTAssertEqual(segments[0], .translatable(prefix: "# ", body: "Fast Local AI"))
        XCTAssertEqual(segments[1], .passthrough("![Demo](https://example.com/demo.png)"))
        XCTAssertEqual(segments[2], .translatable(prefix: "", body: "Run `git clone https://github.com/a/b` to install."))
        XCTAssertEqual(segments[3], .passthrough("```bash"))
        XCTAssertEqual(segments[4], .passthrough("echo \"hello world\""))
        XCTAssertEqual(segments[5], .passthrough("```"))
        XCTAssertEqual(segments[6], .translatable(prefix: "- ", body: "Supports Apple Silicon natively"))
        XCTAssertEqual(segments[7], .passthrough("- 已经包含中文的条目跳过翻译"))

        let (masked, spans) = MarkdownTranslationSplitter.maskInlineCode("Run `git clone` and `swift build` now.")
        XCTAssertEqual(masked, "Run [[C0]] and [[C1]] now.")
        XCTAssertEqual(spans, ["`git clone`", "`swift build`"])
        let restored = MarkdownTranslationSplitter.unmaskInlineCode("立即运行 [[C0]] 和 [[ C1 ]]。", spans: spans)
        XCTAssertEqual(restored, "立即运行 `git clone` 和 `swift build`。")
    }

    // MARK: - 7. v1.3.0 Translation Glossary Polish, Bilingual README Detection & Mutually Exclusive Star Bands

    func testTranslationGlossaryPolishAndBilingualReadmeHeuristics() {
        let raw = "基于克劳德的开源法学硕士 AI 代理存储库，提供命令行界面和拉取请求自动化。"
        let polished = GBTranslationPolish.polish(raw)
        XCTAssertEqual(polished, "基于Claude的开源大语言模型 (LLM) AI 智能体仓库，提供命令行工具 (CLI)和PR自动化。")
        XCTAssertFalse(polished.contains("法学硕士"))
        XCTAssertFalse(polished.contains("存储库"))
        XCTAssertFalse(polished.contains("克劳德"))

        // Multi-language header README (contains tiny Chinese switcher link at top, body is English) must still detect as mostly Latin!
        let bilingualHeaderReadme = """
        English | 简体中文 | 日本語

        An open-source AI agent harness that turns any terminal workflow into a fast, structured coding pipeline with automatic verification and modular skills.
        """
        XCTAssertTrue(
            GBTextHeuristics.isMostlyLatin(bilingualHeaderReadme),
            "English README with a short multilingual header link must still trigger built-in Chinese auto-translation"
        )
    }

    func testDiscoverPlanMutuallyExclusiveStarBandsAndDistinctSeeds() {
        let s1 = FeedPlanBuilder.discoverPlan(channel: .recommended, language: nil, seed: 1)
        let s2 = FeedPlanBuilder.discoverPlan(channel: .recommended, language: nil, seed: 2)
        let s3 = FeedPlanBuilder.discoverPlan(channel: .recommended, language: nil, seed: 3)

        XCTAssertNotEqual(s1.first, s2.first)
        XCTAssertNotEqual(s1.first, s3.first)
        XCTAssertNotEqual(s2.first, s3.first, "Consecutive pull-to-refresh seeds should rotate to distinct buckets")

        let queries: [String] = s1.compactMap { step in
            if case .search(let q, _, _, _) = step { return q }
            return nil
        }
        XCTAssertTrue(queries.contains(where: { $0.contains("stars:150..600") }))
        XCTAssertTrue(queries.contains(where: { $0.contains("stars:600..2000") }))
        XCTAssertTrue(queries.contains(where: { $0.contains("stars:2000..7000") }))
        XCTAssertTrue(queries.contains(where: { $0.contains("stars:7000..22000") }))

        let trendingCount = s1.filter {
            if case .trending = $0 { return true }
            return false
        }.count
        XCTAssertGreaterThanOrEqual(trendingCount, 6, "Recommended plan must include ample zero-quota trending steps")
    }
}

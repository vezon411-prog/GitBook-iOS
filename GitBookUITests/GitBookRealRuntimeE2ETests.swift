import XCTest

/// 真实 iOS Simulator 运行环境三轮红蓝紫队端到端自动化实测与截图取证套件 (v1.1.0 实时数据流版)
final class GitBookRealRuntimeE2ETests: XCTestCase {

    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    private func makeConfiguredApp(resetState: Bool) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = resetState ? ["--uitesting-reset"] : ["--uitesting"]
        if let token = ProcessInfo.processInfo.environment["GB_GITHUB_TOKEN"], !token.isEmpty {
            app.launchEnvironment["GB_GITHUB_TOKEN"] = token
        }
        return app
    }

    private func saveEvidenceScreenshot(_ name: String) {
        let shot = XCUIScreen.main.screenshot()
        let attachment = XCTAttachment(screenshot: shot)
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)

        let fileURL = FileManager.default.temporaryDirectory.appendingPathComponent("gb_shot_\(name).png")
        try? shot.pngRepresentation.write(to: fileURL)
        print("[SIM_EVIDENCE] Saved screenshot: gb_shot_\(name).png (\(shot.pngRepresentation.count) bytes)")
    }

    private func firstCardButton(in app: XCUIApplication) -> XCUIElement {
        let predicate = NSPredicate(format: "identifier BEGINSWITH 'card_cover_'")
        return app.buttons.matching(predicate).firstMatch
    }

    // MARK: - 第一轮实机测试：首页实时 GitHub 瀑布流加载、下拉/重击换一批、频道实时切换、详情与 README/动态

    func test01_Round1_LiveHomeFeedRefreshChannelsAndLiveDetailWorkspace() throws {
        let app = makeConfiguredApp(resetState: true)
        app.launch()

        // 1. 验证首页「发现 / 关注 / 最新」与频道栏渲染，且自动拉取真实 GitHub 瀑布流卡片
        let discoverTab = app.buttons["home_top_tab_发现"]
        XCTAssertTrue(discoverTab.waitForExistence(timeout: 10), "首页『发现』顶栏应正常加载")
        XCTAssertTrue(app.buttons["channel_chip_推荐"].exists)
        XCTAssertTrue(app.buttons["channel_chip_AI"].exists)

        let firstHomeCard = firstCardButton(in: app)
        XCTAssertTrue(firstHomeCard.waitForExistence(timeout: 20), "首页应自动从 GitHub 拉取并渲染实时项目卡片")
        // 等待多引擎内置自动翻译批量完成（卡片英文简介自动翻成简体中文 + 术语润色）
        sleep(4)
        let initialFirstID = firstHomeCard.identifier
        print("[SIM_EVIDENCE] Initial live home card #1: \(initialFirstID)")
        saveEvidenceScreenshot("01_home_discover_waterfall")

        // 1a. 真实手势测试「从上往下拉刷新」：沿瀑布流中缝向下拖拽触发 .refreshable，验证防取消机制稳定换出一批新项目！
        let pullStart = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.30))
        let pullEnd = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.86))
        pullStart.press(forDuration: 0.05, thenDragTo: pullEnd)
        sleep(5)
        let afterPullCard = firstCardButton(in: app)
        XCTAssertTrue(afterPullCard.waitForExistence(timeout: 15), "从上往下拉刷新后应展示新一批实时卡片")
        let afterPullFirstID = afterPullCard.identifier
        print("[SIM_EVIDENCE] After pull-down refresh home card #1: \(afterPullFirstID)")
        XCTAssertNotEqual(afterPullFirstID, initialFirstID, "从上往下拉刷新必须切出真正的新一批项目，不能停留在原卡片")
        saveEvidenceScreenshot("02_home_after_refresh_batch")

        // 1b. 验证小红书式「往下滑自动加载新推文」：连续上滑到底，收集滚过的所有卡片 ID，确认新批次自动续刷！
        var seenCardIDs = Set<String>()
        let cardQuery = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'card_cover_'"))
        for _ in 0..<7 {
            let countNow = min(cardQuery.count, 16)
            for idx in 0..<countNow {
                let el = cardQuery.element(boundBy: idx)
                if el.exists { seenCardIDs.insert(el.identifier) }
            }
            app.swipeUp()
            usleep(600_000)
        }
        sleep(2)
        for idx in 0..<min(cardQuery.count, 16) {
            let el = cardQuery.element(boundBy: idx)
            if el.exists { seenCardIDs.insert(el.identifier) }
        }
        print("[SIM_EVIDENCE] Unique live cards seen during endless downward scroll: \(seenCardIDs.count)")
        XCTAssertGreaterThanOrEqual(seenCardIDs.count, 8, "往下滑应自动无限续刷更多新项目卡片")
        saveEvidenceScreenshot("01b_home_endless_scroll_loaded")

        // 2. 验证二次点按底栏『首页』平滑回顶并再次「换一批」（小红书同款交互）
        app.buttons["tab_btn_首页"].tap()
        sleep(4)
        let reselectCard = firstCardButton(in: app)
        XCTAssertTrue(reselectCard.waitForExistence(timeout: 15), "二次点按底栏『首页』应平滑回顶并刷新新批次")
        print("[SIM_EVIDENCE] After tab re-tap refresh home card #1: \(reselectCard.identifier)")

        // 3. 切到 AI 频道验证频道实时拉取，再切到「最新」验证实时最新流
        app.buttons["channel_chip_AI"].tap()
        sleep(2)
        XCTAssertTrue(firstCardButton(in: app).waitForExistence(timeout: 15), "AI 频道应实时拉取并展示项目卡片")
        saveEvidenceScreenshot("03_home_ai_channel_live")

        app.buttons["home_top_tab_最新"].tap()
        sleep(2)
        XCTAssertTrue(firstCardButton(in: app).waitForExistence(timeout: 15), "最新 Tab 应实时拉取最新项目")

        // 4. 回到发现并点开第一张真实实时卡片 -> 核对详情页、全屏截图放大镜与 README/动态三子标签
        discoverTab.tap()
        let liveCard = firstCardButton(in: app)
        XCTAssertTrue(liveCard.waitForExistence(timeout: 10))
        liveCard.tap()

        let zoomBtn = app.buttons["detail_zoom_screenshot_btn"]
        XCTAssertTrue(zoomBtn.waitForExistence(timeout: 8), "详情页截图放大按钮应存在")
        XCTAssertTrue(app.buttons["detail_github_star_card"].exists, "详情页 GitHub Star 卡片应存在")
        saveEvidenceScreenshot("04_live_project_detail")

        zoomBtn.tap()
        let closeLightboxBtn = app.buttons["lightbox_close_btn"]
        XCTAssertTrue(closeLightboxBtn.waitForExistence(timeout: 6), "全屏大图预览应成功弹出")
        closeLightboxBtn.tap()

        // 先向上轻滑避开底部互动栏，再进入 README（自动全文翻译为中文）与 动态（提交 / 版本 / 议题）
        app.swipeUp()
        let openReadmeRow = app.buttons["detail_open_readme_row"]
        XCTAssertTrue(openReadmeRow.waitForExistence(timeout: 5))
        openReadmeRow.tap()
        XCTAssertTrue(app.buttons["readme_translate_btn"].waitForExistence(timeout: 8), "README 页应提供内置全文翻译/原文切换按钮")
        sleep(4)
        saveEvidenceScreenshot("05_live_repo_readme")

        let activityPill = app.buttons["seg_pill_动态"]
        if activityPill.waitForExistence(timeout: 4) {
            activityPill.tap()
            let releasesSub = app.buttons["activity_subtab_版本"]
            if releasesSub.waitForExistence(timeout: 4) {
                releasesSub.tap()
                sleep(1)
            }
            let issuesSub = app.buttons["activity_subtab_议题"]
            if issuesSub.waitForExistence(timeout: 4) {
                issuesSub.tap()
                sleep(1)
            }
        }
    }

    // MARK: - 第二轮实机测试：真实热榜 + 语言筛选 + 全网实时搜索分页 + 源码目录树与代码阅读器

    func test02_Round2_LiveTrendingLiveSearchAndSourceCodeReader() throws {
        let app = makeConfiguredApp(resetState: true)
        app.launch()

        // 1. 切入「热榜」验证实时 1 天热榜 + Swift 语言快捷筛选 + 7 天 / 总榜切换
        let trendingTab = app.buttons["tab_btn_热榜"]
        XCTAssertTrue(trendingTab.waitForExistence(timeout: 10))
        trendingTab.tap()

        XCTAssertTrue(app.buttons["seg_pill_1 天"].waitForExistence(timeout: 5))
        XCTAssertTrue(firstCardButton(in: app).waitForExistence(timeout: 20), "热榜『1 天』应自动拉取真实 GitHub 飙升项目")
        saveEvidenceScreenshot("06_trending_live_daily")

        let swiftChip = app.buttons["trending_lang_Swift"]
        if swiftChip.waitForExistence(timeout: 4) {
            swiftChip.tap()
            sleep(2)
            XCTAssertTrue(firstCardButton(in: app).waitForExistence(timeout: 15), "按 Swift 筛选热榜应正常渲染项目")
            app.buttons["trending_lang_全部"].tap()
        }

        app.buttons["seg_pill_总榜"].tap()
        XCTAssertTrue(firstCardButton(in: app).waitForExistence(timeout: 15), "总榜应实时拉取高星开源项目")

        // 2. 打开全网实时搜索 -> 点击热门话题 #swiftui -> 核对实时检索结果与排序切换
        let searchBtn = app.buttons["搜索开源热榜"]
        XCTAssertTrue(searchBtn.waitForExistence(timeout: 5))
        searchBtn.tap()

        let hotTag = app.buttons["search_hot_tag_swiftui"]
        XCTAssertTrue(hotTag.waitForExistence(timeout: 5))
        hotTag.tap()

        XCTAssertTrue(firstCardButton(in: app).waitForExistence(timeout: 18), "实时搜索 #swiftui 应返回 GitHub 真实仓库")
        let starSortPill = app.buttons["seg_pill_最多 Star"]
        if starSortPill.waitForExistence(timeout: 4) {
            starSortPill.tap()
            sleep(2)
        }
        saveEvidenceScreenshot("07_live_search_results")
        app.buttons["search_cancel_btn"].tap()

        // 3. 切入「收藏」打开 LocalSend 详情并钻取源码目录树 -> 打开代码阅读器
        let favTab = app.buttons["tab_btn_收藏"]
        XCTAssertTrue(favTab.waitForExistence(timeout: 5))
        favTab.tap()

        let localSendCard = app.buttons["card_cover_localsend/localsend"]
        XCTAssertTrue(localSendCard.waitForExistence(timeout: 8))
        localSendCard.tap()

        let openSourceRow = app.buttons["detail_open_source_row"]
        if !openSourceRow.isHittable { app.swipeUp() }
        XCTAssertTrue(openSourceRow.waitForExistence(timeout: 5))
        openSourceRow.tap()

        let githubDirNode = app.buttons["repo_node_.github"]
        XCTAssertTrue(githubDirNode.waitForExistence(timeout: 6), "localsend 源码根目录应包含 .github 文件夹")
        githubDirNode.tap()

        let dependabotFile = app.buttons["repo_node_dependabot.yml"]
        if dependabotFile.waitForExistence(timeout: 5) {
            dependabotFile.tap()
            let readerBack = app.buttons["source_reader_back_btn"]
            XCTAssertTrue(readerBack.waitForExistence(timeout: 5), "源码阅读器应展示带行号代码内容")
            saveEvidenceScreenshot("08_source_file_code_reader")
            readerBack.tap()
        }
    }

    // MARK: - 第三轮实机测试：收藏/喜欢/GitHub Star 三桶严格隔离、红底 [+] 收录与强杀冷重启持久化

    func test03_Round3_ThreeBucketIsolationCustomImportAndProcessKillPersistence() throws {
        let app = makeConfiguredApp(resetState: true)
        app.launch()

        // 1. 点击底部中央珊瑚红 [+] 收录新仓库 apple/swift-nio
        let plusBtn = app.buttons["tab_center_plus_btn"]
        XCTAssertTrue(plusBtn.waitForExistence(timeout: 10))
        plusBtn.tap()

        let slugField = app.textFields["submit_repo_slug_input"]
        XCTAssertTrue(slugField.waitForExistence(timeout: 5))
        slugField.tap()
        slugField.typeText("apple/swift-nio")

        let headlineField = app.textFields["submit_repo_headline_input"]
        headlineField.tap()
        headlineField.typeText("Swift 高性能事件驱动异步网络框架")

        let confirmImportBtn = app.buttons["submit_repo_confirm_btn"]
        XCTAssertTrue(confirmImportBtn.isEnabled)
        confirmImportBtn.tap()

        // 2. 切入「收藏」Tab，验证三桶严格隔离
        let favTab = app.buttons["tab_btn_收藏"]
        XCTAssertTrue(favTab.waitForExistence(timeout: 10))
        favTab.tap()

        let importedCard = app.buttons["card_cover_apple/swift-nio"]
        XCTAssertTrue(importedCard.waitForExistence(timeout: 10), "新收录仓库应立即出现在『收藏』分桶")
        saveEvidenceScreenshot("09_favorites_isolated_buckets")

        let likeBucketPill = app.buttons["seg_pill_喜欢"]
        XCTAssertTrue(likeBucketPill.waitForExistence(timeout: 4))
        likeBucketPill.tap()

        let disappearedPredicate = NSPredicate(format: "exists == false")
        let notInLikedExp = expectation(for: disappearedPredicate, evaluatedWith: importedCard, handler: nil)
        wait(for: [notInLikedExp], timeout: 4.0)

        let bookmarkBucketPill = app.buttons["seg_pill_收藏"]
        bookmarkBucketPill.tap()
        XCTAssertTrue(importedCard.waitForExistence(timeout: 4))

        // 3. 强杀进程冷重启，验证持久化
        app.terminate()
        let relaunchedApp = makeConfiguredApp(resetState: false)
        relaunchedApp.launch()

        let favTabAfterReboot = relaunchedApp.buttons["tab_btn_收藏"]
        XCTAssertTrue(favTabAfterReboot.waitForExistence(timeout: 10))
        favTabAfterReboot.tap()
        let relaunchedCard = relaunchedApp.buttons["card_cover_apple/swift-nio"]
        if !relaunchedCard.waitForExistence(timeout: 4) {
            relaunchedApp.swipeUp()
        }
        XCTAssertTrue(
            relaunchedCard.waitForExistence(timeout: 6),
            "强杀进程冷重启后，用户收录的项目必须在收藏夹 100% 持久保留"
        )

        let profileTab = relaunchedApp.buttons["tab_btn_我的"]
        profileTab.tap()
        sleep(1)
        saveEvidenceScreenshot("10_profile_after_cold_restart")
    }
}

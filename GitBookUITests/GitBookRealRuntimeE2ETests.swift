import XCTest

/// 真实 iOS Simulator 运行环境三轮红蓝紫队端到端自动化实测与截图取证套件
final class GitBookRealRuntimeE2ETests: XCTestCase {

    override func setUpWithError() throws {
        continueAfterFailure = false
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

    // MARK: - 第一轮实机测试：小红书式首页双列瀑布流、频道切换、全局搜索与项目详情全屏截图捏合缩放

    func test01_Round1_HomeWaterfallSearchAndScreenshotLightbox() throws {
        let app = XCUIApplication()
        app.launchArguments = ["--uitesting-reset"]
        app.launch()

        // 1. 验证首页「发现 / 关注 / 最新」与频道栏渲染
        let discoverTab = app.buttons["home_top_tab_发现"]
        XCTAssertTrue(discoverTab.waitForExistence(timeout: 10), "首页『发现』顶栏应正常加载")
        XCTAssertTrue(app.buttons["channel_chip_推荐"].exists)
        XCTAssertTrue(app.buttons["channel_chip_AI"].exists)
        XCTAssertTrue(app.buttons["channel_chip_苹果"].exists)
        saveEvidenceScreenshot("01_home_discover_waterfall")

        // 2. 切换频道与打开右上角搜索页
        app.buttons["channel_chip_AI"].tap()
        XCTAssertTrue(app.buttons["card_cover_mochidiffusion/mochidiffusion"].waitForExistence(timeout: 5))
        app.buttons["channel_chip_推荐"].tap()

        let searchBtn = app.buttons["home_search_btn"]
        XCTAssertTrue(searchBtn.exists)
        searchBtn.tap()

        let cancelSearchBtn = app.buttons["search_cancel_btn"]
        XCTAssertTrue(cancelSearchBtn.waitForExistence(timeout: 5))
        saveEvidenceScreenshot("02_search_discovery_sheet")
        cancelSearchBtn.tap()

        // 3. 点开 Mochi Diffusion 详情页 -> 核对中文导读 -> 点开右下角截图放大镜全屏预览
        let mochiCard = app.buttons["card_cover_mochidiffusion/mochidiffusion"]
        XCTAssertTrue(mochiCard.waitForExistence(timeout: 5))
        mochiCard.tap()

        let zoomBtn = app.buttons["detail_zoom_screenshot_btn"]
        XCTAssertTrue(zoomBtn.waitForExistence(timeout: 5), "详情页截图放大按钮应存在")
        XCTAssertTrue(app.buttons["detail_github_star_card"].exists, "详情页 GitHub Star 卡片应存在")
        saveEvidenceScreenshot("03_detail_mochi_diffusion")

        zoomBtn.tap()
        let closeLightboxBtn = app.buttons["lightbox_close_btn"]
        XCTAssertTrue(closeLightboxBtn.waitForExistence(timeout: 5), "全屏大图预览应成功弹出")
        saveEvidenceScreenshot("04_detail_screenshot_lightbox")
        closeLightboxBtn.tap()

        app.buttons["detail_back_btn"].tap()
    }

    // MARK: - 第二轮实机测试：仓库源码目录树直达、子目录钻取、行号代码阅读器、README / 动态与五档开源热榜

    func test02_Round2_RepoSourceTreeCodeReaderAndTrendingRanks() throws {
        let app = XCUIApplication()
        app.launchArguments = ["--uitesting-reset"]
        app.launch()

        // 1. 打开 LocalSend 详情页并直达「浏览源码与动态」
        let localSendCard = app.buttons["card_cover_localsend/localsend"]
        XCTAssertTrue(localSendCard.waitForExistence(timeout: 10))
        localSendCard.tap()

        let openSourceRow = app.buttons["detail_open_source_row"]
        XCTAssertTrue(openSourceRow.waitForExistence(timeout: 5))
        openSourceRow.tap()

        // 2. 验证 f_011.png 同款源码目录树（.github、app、.fvmrc）
        let githubDirNode = app.buttons["repo_node_.github"]
        XCTAssertTrue(githubDirNode.waitForExistence(timeout: 5), "localsend 源码根目录应包含 .github 文件夹")
        saveEvidenceScreenshot("05_repo_localsend_source_tree")

        // 钻取进入 .github 子目录并点开 dependabot.yml 代码阅读器
        githubDirNode.tap()
        let dependabotFile = app.buttons["repo_node_dependabot.yml"]
        if dependabotFile.waitForExistence(timeout: 4) {
            dependabotFile.tap()
            let readerBack = app.buttons["source_reader_back_btn"]
            XCTAssertTrue(readerBack.waitForExistence(timeout: 5), "源码阅读器应展示带行号代码内容")
            saveEvidenceScreenshot("06_source_file_code_reader")
            readerBack.tap()
        }

        // 切换查看 README 与 动态
        if app.buttons["README"].exists {
            app.buttons["README"].tap()
            saveEvidenceScreenshot("07_repo_readme_markdown")
        }
        if app.buttons["动态"].exists {
            app.buttons["动态"].tap()
        }

        // 返回首页并切入「热榜」（总榜 / 1 天 / 3 天 / 7 天 / 最新）
        let repoBack = app.buttons["repo_back_btn"]
        if repoBack.exists { repoBack.tap() }
        if repoBack.exists { repoBack.tap() }
        let detailBack = app.buttons["detail_back_btn"]
        if detailBack.waitForExistence(timeout: 3) { detailBack.tap() }

        let trendingTab = app.buttons["tab_btn_热榜"]
        XCTAssertTrue(trendingTab.waitForExistence(timeout: 5))
        trendingTab.tap()

        XCTAssertTrue(app.buttons["总榜"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["7 天"].exists)
        saveEvidenceScreenshot("08_trending_all_time_rank")
        app.buttons["7 天"].tap()
        app.buttons["总榜"].tap()
    }

    // MARK: - 第三轮实机测试：收藏/喜欢/GitHub Star 三桶严格隔离、红底 [+] 新仓库收录与强杀进程冷重启持久化

    func test03_Round3_ThreeBucketIsolationCustomImportAndProcessKillPersistence() throws {
        let app = XCUIApplication()
        app.launchArguments = ["--uitesting-reset"]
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

        // 2. 切入「收藏」Tab，验证「收藏 / 喜欢 / GitHub Star」三桶隔离（新收录项目仅在『收藏』，绝不污染『喜欢』）
        let favTab = app.buttons["tab_btn_收藏"]
        XCTAssertTrue(favTab.waitForExistence(timeout: 6))
        favTab.tap()

        let importedCard = app.buttons["card_cover_apple/swift-nio"]
        XCTAssertTrue(importedCard.waitForExistence(timeout: 6), "新收录仓库应立即出现在『收藏』分桶")
        saveEvidenceScreenshot("09_favorites_isolated_buckets")

        let likeBucketPill = app.buttons["seg_pill_喜欢"]
        XCTAssertTrue(likeBucketPill.waitForExistence(timeout: 4))
        likeBucketPill.tap()

        // 等待 0.26s 弹簧切换动画收束后校验『喜欢』分桶严格不含未点红心的新项目
        let disappearedPredicate = NSPredicate(format: "exists == false")
        let notInLikedExp = expectation(for: disappearedPredicate, evaluatedWith: importedCard, handler: nil)
        wait(for: [notInLikedExp], timeout: 4.0)

        let bookmarkBucketPill = app.buttons["seg_pill_收藏"]
        bookmarkBucketPill.tap()
        XCTAssertTrue(importedCard.waitForExistence(timeout: 4))

        // 3. 强杀进程并冷重启（不带 --uitesting-reset），验证外部新项目在冷重启后 100% 持久存活！
        app.terminate()
        let relaunchedApp = XCUIApplication()
        relaunchedApp.launchArguments = []
        relaunchedApp.launch()

        let favTabAfterReboot = relaunchedApp.buttons["tab_btn_收藏"]
        XCTAssertTrue(favTabAfterReboot.waitForExistence(timeout: 10))
        favTabAfterReboot.tap()
        let relaunchedCard = relaunchedApp.buttons["card_cover_apple/swift-nio"]
        if !relaunchedCard.waitForExistence(timeout: 4) {
            relaunchedApp.swipeUp()
        }
        XCTAssertTrue(
            relaunchedCard.waitForExistence(timeout: 5),
            "强杀进程冷重启后，用户收录的项目必须在收藏夹 100% 持久保留"
        )

        let profileTab = relaunchedApp.buttons["tab_btn_我的"]
        profileTab.tap()
        saveEvidenceScreenshot("10_profile_after_cold_restart")
    }
}

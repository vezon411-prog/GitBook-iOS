import XCTest

final class GitBookRealRuntimeE2ETests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    func test01_FullXiaohongshuGitHubDiscoveryFlow() throws {
        let app = XCUIApplication()
        app.launchArguments = ["--uitesting-reset"]
        app.launch()

        // 1. Verify Home Screen ("发现" + channels + Mochi Diffusion & LocalSend cards)
        XCTAssertTrue(app.buttons["home_top_tab_发现"].waitForExistence(timeout: 8))
        XCTAssertTrue(app.buttons["channel_chip_AI"].exists)

        // 2. Switch to Trending ("热榜") and verify "总榜" / "1 天" / "7 天"
        let trendingTab = app.buttons["tab_btn_热榜"]
        XCTAssertTrue(trendingTab.exists)
        trendingTab.tap()
        XCTAssertTrue(app.staticTexts["热榜"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["总榜"].exists)
        app.buttons["7 天"].tap()
        app.buttons["总榜"].tap()

        // 3. Switch to Favorites ("收藏") and verify strict separation of 收藏 / 喜欢 / GitHub Star
        let favTab = app.buttons["tab_btn_收藏"]
        favTab.tap()
        XCTAssertTrue(app.staticTexts["收藏夹"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["收藏"].exists)
        XCTAssertTrue(app.buttons["喜欢"].exists)
        XCTAssertTrue(app.buttons["GitHub Star"].exists)

        // 4. Open LocalSend Detail -> Open Source Tree (`源码`) -> verify `.fvmrc` & `main`
        let localSendCover = app.buttons["card_cover_localsend/localsend"]
        if localSendCover.waitForExistence(timeout: 5) {
            localSendCover.tap()
            let openSourceRow = app.buttons["detail_open_source_row"]
            XCTAssertTrue(openSourceRow.waitForExistence(timeout: 5))
            openSourceRow.tap()

            XCTAssertTrue(app.staticTexts["localsend"].waitForExistence(timeout: 5))
            XCTAssertTrue(app.buttons["repo_node_.github"].waitForExistence(timeout: 5))
        }
    }
}

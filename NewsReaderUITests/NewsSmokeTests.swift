import XCTest

/// Live end-to-end walkthrough of every user story against the real NewsAPI.
/// Requires a valid key in `Config/Secrets.xcconfig` and network access.
@MainActor
final class NewsSmokeTests: XCTestCase {
    private let app = XCUIApplication()
    private let timeout: TimeInterval = 20

    override func setUp() async throws {
        continueAfterFailure = false
        app.launch()
    }

    func testBrowseCategorySourceArticleAndSearch() throws {
        // 1. Categories
        let technology = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Technology'")).firstMatch
        XCTAssertTrue(technology.waitForExistence(timeout: timeout))
        snapshot("01-categories")

        // 2. Sources for a category
        technology.tap()
        XCTAssertTrue(app.navigationBars["Technology"].waitForExistence(timeout: timeout))
        let firstSource = app.collectionViews.buttons.firstMatch
        XCTAssertTrue(firstSource.waitForExistence(timeout: timeout), "Sources did not load")
        XCTAssertFalse(app.staticTexts["Missing API Key"].exists)
        snapshot("02-sources")

        // 5. Search sources
        let sourceSearch = app.searchFields.firstMatch
        sourceSearch.tap()
        sourceSearch.typeText("tech")
        sleep(1)
        snapshot("03-sources-search")
        sourceSearch.typeText("zzzz")
        sleep(1)
        snapshot("04-sources-no-results")
        clear(sourceSearch)
        XCTAssertTrue(app.collectionViews.buttons.firstMatch.waitForExistence(timeout: timeout))

        // 3. Articles for a source + endless scrolling
        // Ars Technica isn't indexed by `/everything`; this exercises the `/top-headlines` fallback.
        app.collectionViews.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Ars Technica'")).firstMatch.tap()
        let firstArticle = app.collectionViews.buttons.firstMatch
        XCTAssertTrue(firstArticle.waitForExistence(timeout: timeout), "Articles did not load")
        sleep(2)
        snapshot("05-articles")
        for _ in 0..<10 { app.swipeUp(velocity: .fast) }
        sleep(3)
        snapshot("06-articles-scrolled")
        for _ in 0..<10 { app.swipeDown(velocity: .fast) }

        // 5. Search articles (server side)
        let articleSearch = app.searchFields.firstMatch
        articleSearch.tap()
        articleSearch.typeText("apple")
        sleep(4)
        snapshot("07-articles-search")
        clear(articleSearch)
        sleep(3)

        // 4. Article detail in web view
        app.collectionViews.buttons.firstMatch.tap()
        sleep(8)
        snapshot("08-article-webview")
    }

    private func clear(_ field: XCUIElement) {
        let length = (field.value as? String)?.count ?? 0
        field.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: max(length, 20)))
    }

    private func snapshot(_ name: String) {
        let screenshot = XCUIScreen.main.screenshot()
        let attachment = XCTAttachment(screenshot: screenshot)
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}

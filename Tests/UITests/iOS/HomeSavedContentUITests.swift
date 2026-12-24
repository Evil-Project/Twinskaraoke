import XCTest

/// The notice Home and New show over the copy saved on the device, driven by
/// `-UITestHomeSavedContent` on the `-UITestMode` fixtures.
@MainActor
final class HomeSavedContentUITests: XCTestCase {
    override func setUpWithError() throws { continueAfterFailure = false }

    func testHomeAndNewShowTheSavedContentNotice() throws {
        let app = launch(section: "home", savedContent: true)
        let notice = element("home.savedContentNotice", in: app)
        XCTAssertTrue(notice.waitForExistence(timeout: 15), "Expected the saved-content notice on Home.")
        XCTAssertTrue(notice.label.contains("Couldn't Refresh"), "Expected the notice's title in its label, got \(notice.label).")
        let retry = app.buttons["home.retryRefresh"].firstMatch
        XCTAssertTrue(retry.waitForExistence(timeout: 5))
        XCTAssertTrue(retry.isHittable)
        retry.tap()
        // The fixture stays offline. A retry must leave saved shelves reachable.
        XCTAssertTrue(element("HomeSongSection.Made for You.ui-home-song-1", in: app).waitForExistence(timeout: 5))
        XCTAssertTrue(retry.wait(for: \.isEnabled, toEqual: true, timeout: 5))

        let newTab = app.tabBars.buttons["New"].firstMatch
        XCTAssertTrue(newTab.waitForExistence(timeout: 5), "Expected the New tab.")
        newTab.tap()
        XCTAssertTrue(
            app.navigationBars["New"].waitForExistence(timeout: 8),
            "Expected New to open."
        )
        XCTAssertTrue(
            element("home.savedContentNotice", in: app).waitForExistence(timeout: 8),
            "Expected the saved-content notice on New."
        )
        XCTAssertTrue(retry.waitForExistence(timeout: 5))
        XCTAssertTrue(retry.isHittable)
    }

    func testNoNoticeWithoutSavedContent() throws {
        let app = launch(section: "home", savedContent: false)
        XCTAssertTrue(
            element("Home.RecentlyPlayed", in: app).waitForExistence(timeout: 15)
                || app.staticTexts["Made for You"].waitForExistence(timeout: 15),
            "Expected Home's shelves."
        )
        XCTAssertFalse(element("home.savedContentNotice", in: app).exists, "No notice when the shelves are fresh.")
        XCTAssertFalse(app.buttons["home.retryRefresh"].firstMatch.exists)

        app.tabBars.buttons["New"].firstMatch.tap()
        XCTAssertTrue(app.navigationBars["New"].waitForExistence(timeout: 8), "Expected New to open.")
        XCTAssertTrue(app.staticTexts["New Releases"].waitForExistence(timeout: 8), "Expected New's shelves.")
        XCTAssertFalse(element("home.savedContentNotice", in: app).exists, "No notice on New either.")
    }

    private func launch(section: String, savedContent: Bool) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-UITestMode", "1", "-UITestInitialSection", section]
            + (savedContent ? ["-UITestHomeSavedContent"] : [])
        app.launch()
        return app
    }

    private func element(_ identifier: String, in app: XCUIApplication) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: identifier).firstMatch
    }
}

import XCTest

/// Library > Edit, as in Apple Music: hide a category with its checkmark,
/// drag one into place, and Done keeps both.
@MainActor
final class LibraryEditUITests: XCTestCase {
    override func setUpWithError() throws { continueAfterFailure = false }

    func testEditHidesAndReordersLibraryCategories() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-UITestMode", "1", "-UITestInitialSection", "library"]
        app.launch()

        let artistsLink = app.buttons["Artists"].firstMatch
        XCTAssertTrue(artistsLink.waitForExistence(timeout: 15), "Expected the Artists link in Library.")
        let playlistsLink = app.buttons["Playlists"].firstMatch
        let songsLink = app.buttons.matching(NSPredicate(format: "label == 'Songs'")).firstMatch
        XCTAssertLessThan(playlistsLink.frame.minY, songsLink.frame.minY, "Expected the default order first.")

        openEditor(in: app)
        let artistsRow = element("LibraryEdit.row.artists", in: app)
        XCTAssertTrue(artistsRow.waitForExistence(timeout: 5), "Expected Artists in the editor.")
        XCTAssertEqual(artistsRow.value as? String, "1", "Expected every category to start shown.")
        artistsRow.tap()
        XCTAssertEqual(artistsRow.value as? String, "0", "Expected the tap to hide Artists.")
        capture("Library editor", in: app)

        // Drag Songs above Playlists by its reorder grip. (Random Songs, the
        // last row, sits under the tab bar on a phone.)
        let songsGrip = app.buttons.matching(NSPredicate(
            format: "label BEGINSWITH 'Reorder' AND label CONTAINS 'Songs' AND NOT label CONTAINS 'Random'"
        )).firstMatch
        let playlistsRow = element("LibraryEdit.row.playlists", in: app)
        XCTAssertTrue(songsGrip.waitForExistence(timeout: 5), "Expected a reorder grip on Songs.")
        // Drop on the top of Playlists, inside the list: its centre can land
        // Songs after it, and above the list's edge cancels the move.
        let start = songsGrip.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        let end = playlistsRow.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.15))
        start.press(forDuration: 1.0, thenDragTo: end, withVelocity: .slow, thenHoldForDuration: 1.0)
        XCTAssertTrue(waitUntil {
            self.element("LibraryEdit.row.songs", in: app).frame.minY < playlistsRow.frame.minY
        }, "Expected Songs to move above Playlists.")

        app.buttons["LibraryEdit.done"].tap()
        XCTAssertTrue(playlistsLink.waitForExistence(timeout: 5), "Expected Library back after Done.")
        XCTAssertFalse(app.buttons["Artists"].exists, "Expected hidden Artists to leave Library.")
        XCTAssertTrue(songsLink.waitForExistence(timeout: 5), "Expected Songs still in Library.")
        XCTAssertLessThan(songsLink.frame.minY, playlistsLink.frame.minY, "Expected the new order kept.")
        capture("Library after editing", in: app)

        // Showing it again brings it back.
        openEditor(in: app)
        element("LibraryEdit.row.artists", in: app).tap()
        app.buttons["LibraryEdit.done"].tap()
        XCTAssertTrue(app.buttons["Artists"].firstMatch.waitForExistence(timeout: 5), "Expected Artists shown again.")
    }

    private func openEditor(in app: XCUIApplication) {
        let menu = app.buttons["More Library Actions"].firstMatch
        XCTAssertTrue(menu.waitForExistence(timeout: 5), "Expected the Library actions menu.")
        menu.tap()
        let edit = app.buttons["Library.edit"].firstMatch
        XCTAssertTrue(edit.waitForExistence(timeout: 5), "Expected Edit in the Library actions menu.")
        edit.tap()
        XCTAssertTrue(app.buttons["LibraryEdit.done"].waitForExistence(timeout: 5), "Expected the editor's Done button.")
    }

    private func capture(_ name: String, in app: XCUIApplication) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    private func element(_ identifier: String, in app: XCUIApplication) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: identifier).firstMatch
    }

    private func waitUntil(timeout: TimeInterval = 5, _ condition: () -> Bool) -> Bool {
        let deadline = Date().addingTimeInterval(timeout)
        while Date() < deadline {
            if condition() { return true }
            RunLoop.current.run(until: Date().addingTimeInterval(0.2))
        }
        return condition()
    }
}

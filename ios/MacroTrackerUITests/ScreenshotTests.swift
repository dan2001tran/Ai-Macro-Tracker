import XCTest

/// Launches the app against a local server (started by CI) and writes PNGs of each screen to
/// SCREENSHOT_DIR. Not a behavior test: the files are the deliverable, for looking at the design.
/// Buttons are found by name anywhere in the app: a closed iPhone Duo has no tab bar, and its
/// toolbar buttons sit in a column at the side instead of in the navigation bar.
@MainActor
final class ScreenshotTests: XCTestCase {
    func testCaptureScreens() throws {
        let env = ProcessInfo.processInfo.environment
        guard let dir = env["SCREENSHOT_DIR"], let url = env["SCREENSHOT_SERVER_URL"], let token = env["SCREENSHOT_TOKEN"] else {
            throw XCTSkip("Set SCREENSHOT_DIR, SCREENSHOT_SERVER_URL and SCREENSHOT_TOKEN to capture screenshots")
        }
        try FileManager.default.createDirectory(atPath: dir, withIntermediateDirectories: true)

        let app = XCUIApplication()
        app.launchArguments = ["-serverURL", url]
        app.launchEnvironment["MACRO_TOKEN"] = token
        app.launch()

        XCTAssertTrue(app.staticTexts["Logged"].waitForExistence(timeout: 20), "Today screen did not load from \(url)")
        save(app, "1-today", in: dir)

        app.buttons["Add food"].firstMatch.tap()
        XCTAssertTrue(app.navigationBars["Add Food"].waitForExistence(timeout: 5))
        save(app, "2-add-food", in: dir)
        app.buttons["Cancel"].tap()

        app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Grilled chicken thighs")).firstMatch.tap()
        XCTAssertTrue(app.navigationBars["Edit Entry"].waitForExistence(timeout: 5))
        save(app, "2b-edit-entry", in: dir)
        app.buttons["Cancel"].tap()

        app.buttons["History"].firstMatch.tap()
        XCTAssertTrue(app.navigationBars["History"].waitForExistence(timeout: 5))
        let list = app.buttons["List"].firstMatch
        if list.exists { list.tap() }
        XCTAssertTrue(app.buttons["day-row"].firstMatch.waitForExistence(timeout: 10), "History did not load")
        save(app, "5-history-list", in: dir)
        app.buttons["Calendar"].firstMatch.tap()
        sleep(1)
        save(app, "6-history-calendar", in: dir)
        // An iPhone Duo open on its side shows the day beside the calendar, with no row to open or Back to tap.
        let window = app.windows.firstMatch.frame, row = app.buttons["day-row"].firstMatch
        let beside = window.width > window.height && !row.exists
        if !beside { row.tap() }
        XCTAssertTrue(app.staticTexts["Logged"].firstMatch.waitForExistence(timeout: 10))
        save(app, "7-history-day", in: dir)
        if !beside { app.buttons["BackButton"].firstMatch.tap() }

        app.buttons["Foods"].firstMatch.tap()
        XCTAssertTrue(app.navigationBars["Foods"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["Most logged"].waitForExistence(timeout: 10), "Foods list did not load")
        save(app, "3-foods", in: dir)

        app.buttons["Settings"].firstMatch.tap()
        XCTAssertTrue(app.navigationBars["Settings"].waitForExistence(timeout: 5))
        save(app, "4-settings", in: dir)

        app.buttons["Daily targets"].tap()
        XCTAssertTrue(app.navigationBars["Daily Targets"].waitForExistence(timeout: 5))
        save(app, "4b-daily-targets", in: dir)

        // Three days back has nothing logged in the sample data, so Today shows its empty state.
        app.buttons["Today"].firstMatch.tap()
        for _ in 0..<3 { app.buttons["Previous day"].firstMatch.tap() }
        XCTAssertTrue(app.staticTexts["Nothing logged yet"].waitForExistence(timeout: 10), "Empty day did not load")
        save(app, "1b-today-empty", in: dir)
    }

    /// Today and Foods at a large accessibility text size, to check nothing truncates or overlaps.
    func testCaptureLargeText() throws {
        let env = ProcessInfo.processInfo.environment
        guard let dir = env["SCREENSHOT_DIR"], let url = env["SCREENSHOT_SERVER_URL"], let token = env["SCREENSHOT_TOKEN"] else {
            throw XCTSkip("Set SCREENSHOT_DIR, SCREENSHOT_SERVER_URL and SCREENSHOT_TOKEN to capture screenshots")
        }
        try FileManager.default.createDirectory(atPath: dir, withIntermediateDirectories: true)

        let app = XCUIApplication()
        app.launchArguments = ["-serverURL", url, "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityL"]
        app.launchEnvironment["MACRO_TOKEN"] = token
        app.launch()

        // At this size the "Logged" caption sits at the bottom edge, under the tab bar, so whether it
        // shows depends on small layout changes. The summary panel is at the top at every text size
        // and only appears once the day has loaded, so wait for it instead.
        let summary = app.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH %@", "Calories")).firstMatch
        XCTAssertTrue(summary.waitForExistence(timeout: 20),
                      "Today screen did not load from \(url). Screen: \(app.debugDescription.prefix(1500))")
        save(app, "8-today-large-text", in: dir)
        app.buttons["Foods"].firstMatch.tap()
        XCTAssertTrue(app.navigationBars["Foods"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["Most logged"].waitForExistence(timeout: 10), "Foods list did not load")
        save(app, "9-foods-large-text", in: dir)
    }

    private func save(_ app: XCUIApplication, _ name: String, in dir: String) {
        let png = app.screenshot().pngRepresentation
        XCTAssertNoThrow(try png.write(to: URL(fileURLWithPath: dir).appendingPathComponent("\(name).png")))
    }
}

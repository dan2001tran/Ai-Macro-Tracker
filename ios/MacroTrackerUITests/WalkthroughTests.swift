import XCTest

/// Drives the app through its main screens at a watchable pace while CI records the simulator
/// (.github/workflows/walkthrough.yml). Not a behavior test: the video is the deliverable, so a
/// step that misses carries on instead of stopping the recording.
@MainActor
final class WalkthroughTests: XCTestCase {
    private var app: XCUIApplication!

    func testWalkthrough() throws {
        let env = ProcessInfo.processInfo.environment
        guard let dir = env["WALKTHROUGH_DIR"], let url = env["WALKTHROUGH_SERVER_URL"], let token = env["WALKTHROUGH_TOKEN"] else {
            throw XCTSkip("Set WALKTHROUGH_DIR, WALKTHROUGH_SERVER_URL and WALKTHROUGH_TOKEN to record the walkthrough")
        }
        continueAfterFailure = true

        app = XCUIApplication()
        app.launchArguments = ["-serverURL", url]
        app.launchEnvironment["MACRO_TOKEN"] = token
        // The workflow trims the video to start here, cutting the test runner's launch.
        try FileManager.default.createDirectory(atPath: dir, withIntermediateDirectories: true)
        try String(Date().timeIntervalSince1970).write(toFile: "\(dir)/start", atomically: true, encoding: .utf8)
        app.launch()

        // Today: totals against targets, then the logged list.
        XCTAssertTrue(app.staticTexts["Logged"].waitForExistence(timeout: 20), "Today screen did not load from \(url)")
        pause(4)

        // Open an entry to show the editor, bump the servings, save.
        if tap(entry("Grilled chicken thighs")) {
            pause(2)
            let servings = app.textFields.matching(NSPredicate(format: "placeholderValue == '1'")).firstMatch
            if servings.waitForExistence(timeout: 3) {
                servings.tap()
                servings.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: 6) + "2")
                pause(1)
                tap(app.textFields["Food"])  // moves focus so the number commits
                pause(2)
            }
            tap(app.navigationBars.buttons["Save"])
            pause(3)
        }

        // Add a new food by hand.
        if tap(app.navigationBars.buttons["Add food"]) {
            pause(1)
            type("Pho tai, large bowl", into: app.textFields["Food"])
            type("1 bowl (~700g)", into: app.textFields["Serving, e.g. 1 sandwich (~250g)"])
            let macros = app.textFields.matching(NSPredicate(format: "placeholderValue == '0'"))
            for (i, value) in ["520", "38", "62", "12"].enumerated() {
                type(value, into: macros.element(boundBy: i))
            }
            tap(app.textFields["Food"])
            pause(2)
            tap(app.navigationBars.buttons["Save"])
            pause(4)
        }

        // Yesterday, then back to today.
        if tap(app.navigationBars.buttons["Previous day"]) {
            pause(3)
            tap(app.navigationBars.buttons["Next day"])
            pause(2)
        }

        // Settings: server, daily targets, the connector URL for claude.ai.
        if tap(app.tabBars.buttons["Settings"]) {
            XCTAssertTrue(app.navigationBars["Settings"].waitForExistence(timeout: 5))
            pause(3)
            if tap(app.descendants(matching: .any).matching(NSPredicate(format: "label == %@", "Daily targets")).firstMatch) {
                pause(3)
                tap(app.navigationBars.buttons.element(boundBy: 0))
                pause(2)
            }
        }

        // Foods: everything logged before, re-logged with one tap.
        if tap(app.tabBars.buttons["Foods"]) {
            XCTAssertTrue(app.navigationBars["Foods"].waitForExistence(timeout: 5))
            pause(3)
            tap(app.buttons["Log Greek yogurt, 2%"])
            pause(2)
        }

        // Today again, with the second yogurt in the totals.
        if tap(app.tabBars.buttons["Today"]) {
            pause(4)
        }

        // Last, search Foods. Search hides the tab bar, so nothing comes after it.
        if tap(app.tabBars.buttons["Foods"]) {
            pause(1)
            let search = app.searchFields.firstMatch
            if tap(search) {
                search.typeText("chicken")
                pause(4)
            }
        }

        try String(Date().timeIntervalSince1970).write(toFile: "\(dir)/end", atomically: true, encoding: .utf8)
    }

    private func entry(_ name: String) -> XCUIElement {
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", name)).firstMatch
    }

    @discardableResult
    private func tap(_ element: XCUIElement) -> Bool {
        guard element.waitForExistence(timeout: 5) else {
            XCTFail("Missing \(element)")
            return false
        }
        element.tap()
        return true
    }

    private func type(_ text: String, into field: XCUIElement) {
        guard tap(field) else { return }
        field.typeText(text)
        pause(0.6)
    }

    private func pause(_ seconds: TimeInterval) {
        Thread.sleep(forTimeInterval: seconds)
    }
}

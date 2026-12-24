import XCTest

/// Drives the app through its main screens at a watchable pace while CI records the simulator
/// (.github/workflows/walkthrough.yml). Not a behavior test: the video is the deliverable, so a
/// step that misses carries on instead of stopping the recording. Buttons are found by name
/// anywhere in the app, for the reason given in ScreenshotTests.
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
        try FileManager.default.createDirectory(atPath: dir, withIntermediateDirectories: true)
        app.launch()
        // The workflow trims the video to start here, cutting the test runner's launch.
        try String(Date().timeIntervalSince1970).write(toFile: "\(dir)/start", atomically: true, encoding: .utf8)

        // Today: totals against targets, then the logged list.
        XCTAssertTrue(app.staticTexts["Logged"].waitForExistence(timeout: 20), "Today screen did not load from \(url)")
        pause(4)

        // Open an entry to show the editor, step the servings from 1.5 to 2, save.
        if tap(entry("Grilled chicken thighs")) {
            pause(2)
            if tap(app.buttons["More servings"]) {
                pause(2)
            }
            saveOrCancel()
            pause(3)
        }

        // Add a new food by hand.
        if tap(app.buttons["Add food"].firstMatch) {
            pause(1)
            type("Pho tai, large bowl", into: app.textFields["Food"])
            type("1 bowl (~700g)", into: app.textFields["Serving"])
            for (label, value) in [("Calories", "520"), ("Protein", "38"), ("Carbs", "62"), ("Fat", "12")] {
                type(value, into: app.textFields[label])
            }
            focus(app.textFields["Food"])
            pause(2)
            if tap(app.buttons["Lunch"]) { pause(2) }
            saveOrCancel()
            pause(4)
        }

        // Yesterday, then back to today.
        if tap(app.buttons["Previous day"].firstMatch) {
            pause(3)
            tap(app.buttons["Next day"].firstMatch)
            pause(2)
        }

        // History: earlier days as a list, then the month calendar, then one day opened.
        if tap(app.buttons["History"].firstMatch) {
            // The app remembers the calendar from the last recording on this simulator.
            tap(app.buttons["List"].firstMatch)
            pause(3)
            if tap(app.buttons["Calendar"].firstMatch) {
                pause(3)
                // The calendar selects a day; its card underneath opens it.
                if tap(app.buttons["Yesterday"]) {
                    pause(2)
                    if tap(app.buttons["day-row"].firstMatch) {
                        pause(3)
                        tap(app.buttons["BackButton"].firstMatch)
                        pause(2)
                    }
                }
            }
        }

        // Settings: server, daily targets, the connector URL for claude.ai.
        if tap(app.buttons["Settings"].firstMatch) {
            XCTAssertTrue(app.navigationBars["Settings"].waitForExistence(timeout: 5))
            pause(3)
            if tap(app.descendants(matching: .any).matching(NSPredicate(format: "label == %@", "Daily targets")).firstMatch) {
                pause(3)
                tap(app.buttons["BackButton"].firstMatch)
                pause(2)
            }
        }

        // Foods: everything logged before, re-logged with one tap.
        if tap(app.buttons["Foods"].firstMatch) {
            XCTAssertTrue(app.navigationBars["Foods"].waitForExistence(timeout: 5))
            pause(3)
            tap(app.buttons["Log Greek yogurt, 2%"])
            pause(2)
        }

        // Today again, with the second yogurt in the totals.
        if tap(app.buttons["Today"].firstMatch) {
            pause(4)
        }

        // Last, search Foods. Search hides the tab bar, so nothing comes after it.
        if tap(app.buttons["Foods"].firstMatch) {
            pause(1)
            let search = app.searchFields.firstMatch
            // iOS 27 hides the search field when Foods is opened again, until the list is pulled down.
            if !search.waitForExistence(timeout: 1) { app.swipeDown() }
            type("chicken", into: search)
            pause(4)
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

    /// Taps until the field has keyboard focus. typeText into an unfocused field ends the test,
    /// which would cut the video short, so callers skip typing when this returns false.
    @discardableResult
    private func focus(_ field: XCUIElement, at offset: CGVector = CGVector(dx: 0.5, dy: 0.5)) -> Bool {
        guard field.waitForExistence(timeout: 5) else {
            XCTFail("Missing \(field)")
            return false
        }
        for _ in 0..<4 {
            scrollIntoView(field)
            field.coordinate(withNormalizedOffset: offset).tap()
            pause(0.5)
            if (field.value(forKey: "hasKeyboardFocus") as? Bool) == true { return true }
        }
        XCTFail("Could not focus \(field)")
        return false
    }

    /// Scrolls the form when the field is under the keyboard or off the top, as on a closed iPhone
    /// Duo, where a tap would land on the keyboard instead. Leaves a field in view where it is.
    private func scrollIntoView(_ field: XCUIElement) {
        let keyboard = app.keyboards.firstMatch
        guard keyboard.exists else { return }
        let top = app.frame.height * 0.15
        let bottom = keyboard.frame.minY - 50 // the word suggestions above the keys
        let y = field.frame.midY
        guard y < top || y > bottom else { return }
        let middle = (top + bottom) / 2, reach = (bottom - top) / 2
        let move = min(max(middle - y, -reach), reach)
        let start = app.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: app.frame.width * 0.3, dy: middle - move / 2))
        start.press(forDuration: 0.05, thenDragTo: start.withOffset(CGVector(dx: 0, dy: move)),
                    withVelocity: .default, thenHoldForDuration: 0.1)
    }

    private func type(_ text: String, into field: XCUIElement) {
        guard focus(field) else { return }
        field.typeText(text)
        pause(0.6)
    }

    /// Saves the open editor, or cancels it if a field didn't fill and Save is disabled.
    private func saveOrCancel() {
        let save = app.buttons["Save"].firstMatch
        if save.waitForExistence(timeout: 3), save.isEnabled {
            save.tap()
        } else {
            XCTFail("Save was disabled")
            tap(app.buttons["Cancel"])
        }
    }

    private func pause(_ seconds: TimeInterval) {
        Thread.sleep(forTimeInterval: seconds)
    }
}

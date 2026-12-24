import XCTest

/// Measures what screenshots can't prove: tap areas, level figures and a reachable Save button.
/// Needs the same local server as ScreenshotTests, and runs on an ordinary iPhone and a closed iPhone Duo.
@MainActor
final class LayoutTests: XCTestCase {
    private var app: XCUIApplication!

    private func launch(_ arguments: [String] = []) throws {
        let env = ProcessInfo.processInfo.environment
        guard let url = env["SCREENSHOT_SERVER_URL"], let token = env["SCREENSHOT_TOKEN"] else {
            throw XCTSkip("Set SCREENSHOT_SERVER_URL and SCREENSHOT_TOKEN to measure the layout")
        }
        continueAfterFailure = true
        app = XCUIApplication()
        app.launchArguments = ["-serverURL", url] + arguments
        app.launchEnvironment["MACRO_TOKEN"] = token
        app.launch()
        XCTAssertTrue(panel("Calories").waitForExistence(timeout: 20), "Today screen did not load from \(url)")
    }

    func testTapAreas() throws {
        try launch()
        app.buttons["Add food"].firstMatch.tap()
        for name in ["Fewer servings", "More servings", "Breakfast", "Lunch", "Dinner", "Snacks"] { checkTapArea(name) }
        app.buttons["Cancel"].tap()
        app.buttons["History"].firstMatch.tap()
        for name in ["List", "Calendar"] { checkTapArea(name) }
        app.buttons["Calendar"].firstMatch.tap()
        for name in ["Previous month", "Next month"] { checkTapArea(name) }
    }

    /// Calories and protein stay level, and no figure takes a second line.
    func testSummaryFigures() throws {
        for size in ["L", "XXXL", "AccessibilityL", "AccessibilityXXXL"] {
            try launch(["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategory\(size)"])
            let calories = texts("Calories"), protein = texts("Protein")
            guard calories.count == 5, protein.count == 5 else { XCTFail("Unexpected summary at \(size)"); continue }
            if !size.hasPrefix("Accessibility") {
                XCTAssertEqual(calories[2].frame.maxY, protein[2].frame.maxY, accuracy: 0.5, "Figures not level at \(size)")
            }
            for name in ["Carbs", "Fat"] {
                let row = texts(name)
                guard row.count == 2 else { XCTFail("Unexpected \(name) row at \(size)"); continue }
                // Title and figure share a text style, so a wrapped one is about twice as tall as the other.
                XCTAssertEqual(row[0].frame.height, row[1].frame.height, accuracy: row[0].frame.height * 0.5, "\(name) wraps at \(size)")
            }
            // The standing is smaller text than the title beside it.
            for cell in [calories, protein] {
                XCTAssertLessThan(cell[1].frame.height, cell[0].frame.height * 1.3, "Standing wraps at \(size)")
            }
        }
    }

    func testSaveStaysReachableWhileTyping() throws {
        try launch()
        app.buttons["Add food"].firstMatch.tap()
        let field = app.textFields["Calories"]
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        let before = ["Cancel", "Save"].map { app.buttons[$0].firstMatch.frame }
        field.tap()
        XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: 5))
        sleep(1)
        XCTAssertEqual(["Cancel", "Save"].map { app.buttons[$0].firstMatch.frame }, before, "The sheet's bar moved")
        app.buttons["Cancel"].tap()
        XCTAssertTrue(field.waitForNonExistence(timeout: 5), "Cancel did not close the sheet")
    }

    private func checkTapArea(_ name: String) {
        let button = app.buttons[name].firstMatch
        XCTAssertTrue(button.waitForExistence(timeout: 5), "Missing \(name)")
        let size = button.frame.size
        print("TAP AREA \(name): \(button.frame)")
        // Frames come back rounded to the pixel, so allow a fraction of a point.
        XCTAssertGreaterThanOrEqual(size.width, 43.9, name)
        XCTAssertGreaterThanOrEqual(size.height, 43.9, name)
    }

    /// One cell of the summary panel, which VoiceOver reads as a single element.
    private func panel(_ name: String) -> XCUIElement {
        app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH %@", "\(name), ")).firstMatch
    }

    private func texts(_ name: String) -> [XCUIElement] {
        panel(name).staticTexts.allElementsBoundByIndex
    }
}

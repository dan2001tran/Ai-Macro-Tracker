import XCTest

/// Measures what screenshots can't prove: tap areas, level figures and a reachable Save button.
/// Needs the same local server as ScreenshotTests, and runs on an ordinary iPhone and a closed iPhone Duo.
/// CI can't unfold a Duo, so run testDayPanes by hand in each open pose. When partly
/// folded, set TEST_RUNNER_LAYOUT_FOLDED=1 for xcodebuild and run testFoldAtLargeText too.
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
        // VoiceOver reads the picked meal as selected, and only that one.
        for name in ["Breakfast", "Snacks"] {
            app.buttons[name].firstMatch.tap()
            XCTAssertEqual(["Breakfast", "Lunch", "Dinner", "Snacks"].filter { app.buttons[$0].firstMatch.isSelected }, [name])
        }
        app.buttons["Cancel"].tap()
        app.buttons["History"].firstMatch.tap()
        for name in ["List", "Calendar"] { checkTapArea(name) }
        app.buttons["Calendar"].firstMatch.tap()
        for name in ["Previous month", "Next month"] { checkTapArea(name) }
    }

    /// The empty day's button hugs its label, so only its own padding keeps the words inside the capsule.
    /// Its frame is the capsule's bounds, because the glass is drawn on the button itself. The label is not
    /// an element of its own (SwiftUI folds it into the button), so its letters are found in a screenshot.
    func testAddFoodLabelClearsItsCapsule() throws {
        for size in ["L", "XXXL", "AccessibilityL", "AccessibilityXXXL"] {
            try launch(["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategory\(size)"])
            // Three days back has nothing logged in the sample data. The toolbar's plus is "Add food".
            for _ in 0..<3 { app.buttons["Previous day"].firstMatch.tap() }
            let button = app.buttons.matching(NSPredicate(format: "label == %@", "Add Food")).firstMatch
            guard button.waitForExistence(timeout: 10) else { XCTFail("No Add Food button at \(size)"); continue }
            // It exists while off screen or under the tab bar too, where a screenshot would miss it.
            let tabBar = app.tabBars.firstMatch
            let bottom = tabBar.exists ? tabBar.frame.minY : app.frame.maxY
            var inView: Bool { button.isHittable && button.frame.maxY <= bottom }
            // The log is the last scroll view.
            for _ in 0..<5 where !inView { app.scrollViews.allElementsBoundByIndex.last?.swipeUp() }
            guard inView else { XCTFail("Add Food is out of reach at \(size): \(button.frame)"); continue }

            let image = button.screenshot().image.cgImage!
            let scale = CGFloat(image.width) / button.frame.width
            let pixels = rgba(image)
            // Blue over red: the indigo letters pass 110 in light and dark, the glass and its glow stay under 40.
            let columns = stride(from: 0, to: pixels.count, by: 4)
                .filter { Int(pixels[$0 + 2]) - Int(pixels[$0]) > 70 }
                .map { $0 / 4 % image.width }
            guard let first = columns.min(), let last = columns.max() else { XCTFail("No label in Add Food at \(size)"); continue }
            let left = CGFloat(first) / scale, right = CGFloat(image.width - 1 - last) / scale
            print("ADD FOOD \(size): capsule \(button.frame), clear \(left) left, \(right) right")
            XCTAssertGreaterThanOrEqual(min(left, right), 16, "Label too close to the capsule's edge at \(size)")
        }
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
                XCTAssertFalse(row[0].frame.intersects(row[1].frame), "\(name) overlaps at \(size)")
                // A monospaced figure is about half its height wide per character. Less means it was cut off or wrapped.
                let figure = row[1].frame
                XCTAssertGreaterThan(figure.width / CGFloat(row[1].label.count) / figure.height, 0.48, "\(name) cut off at \(size)")
            }
            for cell in [calories, protein] {
                XCTAssertFalse(cell[0].frame.intersects(cell[1].frame), "Standing overlaps its title at \(size)")
                XCTAssertLessThan(cell[1].frame.height, cell[0].frame.height * 1.3, "Standing wraps at \(size)")
            }
        }
    }

    /// Edit Entry, because its Save is enabled from the start.
    func testSaveStaysReachableWhileTyping() throws {
        try launch()
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Banh mi")).firstMatch.tap()
        let field = app.textFields["Calories"]
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        let bar = ["Cancel", "Save"].map { app.buttons[$0].firstMatch }
        let before = bar.map(\.frame)
        field.tap()
        XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: 5))
        // Scrolling the form is what used to carry the bar off the top of a closed Duo.
        let start = field.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0))
        start.press(forDuration: 0.05, thenDragTo: start.withOffset(CGVector(dx: 0, dy: -120)))
        sleep(1)
        XCTAssertEqual(bar.map(\.frame), before, "The sheet's bar moved")
        for button in bar {
            XCTAssertTrue(app.frame.contains(button.frame) && button.isHittable, "\(button.label) is out of reach")
        }
        app.buttons["Cancel"].tap()
        XCTAssertTrue(field.waitForNonExistence(timeout: 5), "Cancel did not close the sheet")
    }

    /// The summary stays still beside the log when the display is wider than tall, and sits above it otherwise.
    func testDayPanes() throws {
        try launch()
        let folded = ProcessInfo.processInfo.environment["LAYOUT_FOLDED"] != nil
        // The app's own frame stays portrait on an open Duo; its window turns.
        let screen = app.windows.firstMatch.frame
        let calories = panel("Calories"), protein = panel("Protein"), logged = app.staticTexts["Logged"].firstMatch
        let rows = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "P "))
        if folded {
            let fold = foldBand
            for item in app.staticTexts.allElementsBoundByIndex + app.buttons.allElementsBoundByIndex {
                XCTAssertFalse(item.frame.intersects(fold), "\(item.label) rests in the fold: \(item.frame)")
            }
        }
        guard screen.width > screen.height else {
            XCTAssertLessThan(protein.frame.maxY, logged.frame.minY, "The log is not below the summary")
            // Carbs and fat, then the gap between the cards.
            if folded {
                XCTAssertGreaterThanOrEqual(logged.frame.minY, screen.midY + 20, "The log does not start below the fold")
            } else {
                XCTAssertLessThan(logged.frame.minY - protein.frame.maxY, 80, "Gap below the summary")
            }
            return
        }
        XCTAssertLessThan(protein.frame.maxX, logged.frame.minX, "The log is not beside the summary")
        XCTAssertGreaterThanOrEqual(rows.count, 5)
        for row in rows.allElementsBoundByIndex { XCTAssertTrue(screen.contains(row.frame), "\(row.label) needs scrolling") }

        // Larger text, so the log is long enough to scroll.
        try launch(["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryXXXL"])
        let before = [calories.frame, protein.frame], top = logged.frame.minY
        let start = rows.element(boundBy: 2).coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        start.press(forDuration: 0.05, thenDragTo: start.withOffset(CGVector(dx: 0, dy: -200)))
        XCTAssertLessThan(logged.frame.minY, top, "The log did not scroll")
        XCTAssertEqual([calories.frame, protein.frame], before, "Scrolling the log moved the summary")
    }

    /// At the largest sizes too, each pane ends at the fold, so nothing rests in it at any scroll position,
    /// and no line of an upright summary is cut there.
    func testFoldAtLargeText() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["LAYOUT_FOLDED"] != nil, "Needs a partly folded iPhone Duo")
        for size in ["AccessibilityXL", "AccessibilityXXL", "AccessibilityXXXL"] {
            try launch(["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategory\(size)"])
            // Pane edges are rounded to the pixel.
            let fold = foldBand.insetBy(dx: 0.5, dy: 0.5)
            let panes = app.scrollViews.allElementsBoundByIndex.map(\.frame)
            XCTAssertEqual(panes.count, 2, "Expected two panes at \(size)")
            for pane in panes { XCTAssertFalse(pane.intersects(fold), "A pane crosses the fold at \(size): \(pane)") }
            let calories = panel("Calories").frame, logged = app.staticTexts["Logged"].firstMatch.frame
            XCTAssertTrue(panes.contains { $0.contains(calories) }, "Calories cut off at \(size): \(calories)")
            XCTAssertTrue(panes.contains { $0.contains(logged) }, "The log is cut off at \(size): \(logged)")
            if app.windows.firstMatch.frame.width < app.windows.firstMatch.frame.height {
                let summary = app.scrollViews.element(boundBy: 0)
                checkNoCutLine(summary, "at rest at \(size)")
                // Far enough to collapse the title first, or the summary springs back.
                for distance in [-120, -45, -45, -45, -45] {
                    let start = summary.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.85))
                    start.press(forDuration: 0.05, thenDragTo: start.withOffset(CGVector(dx: 0, dy: distance)),
                                withVelocity: 150, thenHoldForDuration: 0.2)
                    sleep(1)
                    checkNoCutLine(summary, "scrolled at \(size)")
                }
                XCTAssertLessThan(panel("Calories").frame.minY, calories.minY, "The summary did not scroll at \(size)")
            }
            let last = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "P ")).allElementsBoundByIndex.last!
            for _ in 0..<12 where !last.isHittable { app.scrollViews.element(boundBy: 1).swipeUp() }
            XCTAssertTrue(last.isHittable, "The last entry is out of reach at \(size)")
        }
    }

    /// Letters reaching a pane's last two points were cut in half. Only a screenshot shows it: frames ignore clipping.
    private func checkNoCutLine(_ pane: XCUIElement, _ when: String) {
        let image = pane.screenshot().image.cgImage!
        let scale = CGFloat(image.width) / pane.frame.width
        // Clear of the card's rounded corners.
        let strip = image.cropping(to: CGRect(x: 45 * scale, y: CGFloat(image.height) - 2 * scale - 1,
                                              width: CGFloat(image.width) - 90 * scale, height: 2 * scale))!
        let pixels = rgba(strip)
        // Blue only: text is dark in it, while the indigo progress line, which may end right at the edge, is not.
        let blue = stride(from: 2, to: pixels.count, by: 4).map { Int(pixels[$0]) }
        print("CUT LINE \(when): \(image.width)x\(image.height), blue \(blue.min()!) to \(blue.max()!)")
        XCTAssertLessThan(blue.max()! - blue.min()!, 60, "A line is cut at the fold, \(when)")
    }

    /// Four bytes a pixel, rows from the top.
    private func rgba(_ image: CGImage) -> [UInt8] {
        var pixels = [UInt8](repeating: 0, count: image.width * image.height * 4)
        CGContext(data: &pixels, width: image.width, height: image.height, bitsPerComponent: 8, bytesPerRow: image.width * 4,
                  space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
            .draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
        return pixels
    }

    /// The log is always there, however little room large text leaves for it.
    func testLogAtLargeText() throws {
        for size in ["XXXL", "AccessibilityM", "AccessibilityL", "AccessibilityXL", "AccessibilityXXL", "AccessibilityXXXL"] {
            try launch(["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategory\(size)"])
            XCTAssertTrue(app.staticTexts["Logged"].firstMatch.exists, "The log is missing at \(size)")
        }
    }

    /// The centre 40 points of an open Duo, which the fold takes up.
    private var foldBand: CGRect {
        let screen = app.windows.firstMatch.frame
        return screen.width > screen.height ? CGRect(x: screen.midX - 20, y: 0, width: 40, height: screen.height)
                                            : CGRect(x: 0, y: screen.midY - 20, width: screen.width, height: 40)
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

import XCTest

/// Measures what screenshots can't prove: tap areas, level figures and a reachable Save button.
/// Needs the same local server as ScreenshotTests, and runs on an ordinary iPhone and a closed iPhone Duo.
/// CI can't unfold a Duo, so run testDayPanes and the tests with "Beside" or "Forms" in their names by hand in
/// each open pose. When partly folded, set TEST_RUNNER_LAYOUT_FOLDED=1 for xcodebuild and run testFoldAtLargeText too.
/// testLogKeepsItsPlaceWhenClosed changes pose itself, so it needs a script on the Mac: set TEST_RUNNER_REQ_DIR to a
/// folder where that script answers each `<name>.req` ("pose open-side") with an empty `<name>.ok` once the Duo is there.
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
            // The app's own frame stays portrait on an open Duo; its window turns.
            let tabBar = app.tabBars.firstMatch
            let bottom = tabBar.exists ? tabBar.frame.minY : app.windows.firstMatch.frame.maxY
            var inView: Bool { button.isHittable && button.frame.maxY <= bottom }
            // The log is the last scroll view.
            for _ in 0..<5 where !inView { app.scrollViews.allElementsBoundByIndex.last?.swipeUp() }
            guard inView else { XCTFail("Add Food is out of reach at \(size): \(button.frame)"); continue }

            let image = button.screenshot().image.cgImage!
            // On an open Duo's side the image comes back a quarter turn round, so the capsule's width runs down it.
            let turned = (image.width > image.height) != (button.frame.width > button.frame.height)
            let length = turned ? image.height : image.width
            let scale = CGFloat(length) / button.frame.width
            let pixels = rgba(image)
            // Blue over red: the indigo letters pass 110 in light and dark, the glass and its glow stay under 40.
            let along = stride(from: 0, to: pixels.count, by: 4)
                .filter { Int(pixels[$0 + 2]) - Int(pixels[$0]) > 70 }
                .map { turned ? $0 / 4 / image.width : $0 / 4 % image.width }
            guard let first = along.min(), let last = along.max() else { XCTFail("No label in Add Food at \(size)"); continue }
            let start = CGFloat(first) / scale, end = CGFloat(length - 1 - last) / scale
            print("ADD FOOD \(size): capsule \(button.frame), image turned \(turned), clear \(start) and \(end) at its ends")
            XCTAssertGreaterThanOrEqual(min(start, end), 16, "Label too close to the capsule's edge at \(size)")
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
        // The app's own frame stays portrait on an open Duo; its window turns.
        let screen = app.windows.firstMatch.frame
        for button in bar {
            XCTAssertTrue(screen.contains(button.frame) && button.isHittable, "\(button.label) is out of reach")
        }
        app.buttons["Cancel"].tap()
        XCTAssertTrue(field.waitForNonExistence(timeout: 5), "Cancel did not close the sheet")
    }

    /// The summary stays still beside the log when the display is wider than tall, and sits above it otherwise.
    func testDayPanes() async throws {
        try launch()
        let folded = ProcessInfo.processInfo.environment["LAYOUT_FOLDED"] != nil
        // The app's own frame stays portrait on an open Duo; its window turns.
        let screen = app.windows.firstMatch.frame
        let calories = panel("Calories"), protein = panel("Protein"), logged = app.staticTexts["Logged"].firstMatch
        let rows = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "P "))
        checkFoldIsClear("Today")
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
        if rows.count < 5 {
            // Seven rows fit at the usual text size and overflow at XXXL, which five don't.
            try await addTemporaryEntries(7 - rows.count)
            try launch()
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

    /// Closing or opening the Duo keeps the meal row at the top of the log in view, and going back puts it where it was.
    func testLogKeepsItsPlaceWhenClosed() async throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["REQ_DIR"] != nil, "Needs a script that changes the iPhone Duo's pose")
        try launch()
        // Enough to scroll at the usual text size on the open display too.
        try await addTemporaryEntries(12)
        let rows = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "P "))
        for size in ["L", "XXXL", "AccessibilityL"] {
            for (start, other) in [("closed-portrait", "open-side"), ("open-side", "closed-portrait")] {
                let when = "at \(size), starting \(start)"
                try pose(start)
                try launch(["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategory\(size)"])
                let atRest = rows.firstMatch.frame.minY
                app.scrollViews.allElementsBoundByIndex.last?.swipeUp()
                sleep(1)
                let scrolled = atRest - rows.firstMatch.frame.minY
                guard scrolled >= 100 else { XCTFail("The log only scrolled \(scrolled) pt \(when)"); continue }
                let top = rows.allElementsBoundByIndex.first { $0.frame.minY >= visibleLog(at: $0.frame).minY && $0.isHittable }
                guard let top else { XCTFail("No meal row in view \(when)"); continue }
                let label = top.label, before = top.frame
                // By name, because the rows are rebuilt and may be numbered differently.
                let row = rows.matching(NSPredicate(format: "label == %@", label)).firstMatch

                try pose(other)
                // Only in view, not at the same height: the layouts differ, and the end of the log can stop it sooner.
                let moved = row.frame, visible = visibleLog(at: moved)
                XCTAssertTrue(row.isHittable && moved.minY >= visible.minY - 8 && moved.maxY <= visible.maxY + 8,
                              "\(label) left the view in \(other) \(when): \(before) before, \(moved) after, log \(visible)")

                try pose(start)
                let after = row.frame
                XCTAssertTrue(row.isHittable, "\(label) is out of view back in \(start) \(when): \(before) before, \(after) after")
                XCTAssertEqual(after.minY, before.minY, accuracy: 20, "\(label) moved \(when)")
                print("LOG PLACE \(when): \(label) at \(before.minY), \(other) \(moved.minY), back \(after.minY)")
            }
        }
        try pose("open-side")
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

    /// History shows a day beside the list or calendar on a display wider than tall. Elsewhere it opens on the
    /// list, and a day covers it until Back.
    func testHistoryDayBesideList() throws {
        try launch()
        app.buttons["History"].firstMatch.tap()
        // The app remembers the calendar. A launch argument would pin the choice for the whole test.
        app.buttons["List"].firstMatch.tap()
        let rows = app.buttons.matching(identifier: "day-row")
        XCTAssertTrue(rows.firstMatch.waitForExistence(timeout: 10), "History did not open on the list")
        let logged = app.staticTexts["Logged"].firstMatch
        guard isWide else {
            XCTAssertFalse(logged.exists, "A day shows before one was opened")
            let row = rows.firstMatch, title = dayTitle(row), figure = dayCalories(row)
            XCTAssertFalse(row.isSelected, "A row is marked with no day beside it")
            row.tap()
            XCTAssertTrue(logged.waitForExistence(timeout: 10), "The day did not open")
            XCTAssertTrue(app.staticTexts[title].firstMatch.exists, "The day is not \(title)")
            XCTAssertTrue(app.staticTexts["\(figure) kcal"].firstMatch.waitForExistence(timeout: 10), "Not \(title)'s entries")
            app.buttons["BackButton"].firstMatch.tap()
            XCTAssertTrue(rows.firstMatch.waitForExistence(timeout: 5), "Back did not return to the list")
            XCTAssertTrue(logged.waitForNonExistence(timeout: 5), "The day is still showing")
            return
        }
        XCTAssertTrue(logged.waitForExistence(timeout: 10), "No day beside the list")
        XCTAssertGreaterThanOrEqual(rows.count, 2)
        var title = ""
        for index in [1, 0] {
            let row = rows.element(boundBy: index)
            title = dayTitle(row)
            let figure = dayCalories(row)
            row.tap()
            let shown = app.staticTexts.matching(NSPredicate(format: "label == %@", "\(figure) kcal")).firstMatch
            XCTAssertTrue(shown.waitForExistence(timeout: 10), "\(title)'s entries did not show")
            XCTAssertGreaterThan(shown.frame.minX, row.frame.maxX, "The day is not beside the list")
            XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label == %@", title)).allElementsBoundByIndex
                .contains { $0.frame.minX > row.frame.maxX }, "The day is not titled \(title)")
            XCTAssertEqual(rows.allElementsBoundByIndex.map(\.isSelected), (0..<rows.count).map { $0 == index }, "Wrong row marked")
        }
        checkFoldIsClear("History's list")

        app.buttons["Calendar"].firstMatch.tap()
        let cell = app.buttons[title].firstMatch
        XCTAssertTrue(cell.waitForExistence(timeout: 5))
        XCTAssertTrue(cell.isSelected, "\(title) is not marked in the calendar")
        XCTAssertGreaterThanOrEqual(cell.frame.width, 43.9, "Calendar days are too narrow")
        XCTAssertFalse(rows.firstMatch.exists, "The card under the calendar repeats the day")
        checkFoldIsClear("History's calendar")
        app.buttons["Previous month"].firstMatch.tap()
        XCTAssertTrue(app.staticTexts[title].firstMatch.exists, "Changing month changed the day")
    }

    /// An edit beside the list changes that day's row without leaving the screen. It is undone afterwards.
    func testEditBesideListUpdatesItsRow() throws {
        try launch()
        try XCTSkipUnless(isWide, "Needs an iPhone Duo open on its side")
        app.buttons["History"].firstMatch.tap()
        // The app remembers the calendar. A launch argument would pin the choice for the whole test.
        app.buttons["List"].firstMatch.tap()
        let row = app.buttons.matching(identifier: "day-row").firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 10))
        row.tap()
        let before = dayCalories(row)
        for button in ["More servings", "Fewer servings"] {
            let entry = app.buttons.matching(NSPredicate(format: "label CONTAINS %@ AND identifier != %@", "P ", "day-row"))
                .allElementsBoundByIndex.first { $0.frame.minX > row.frame.maxX }
            guard let entry else { XCTFail("No entry beside the list"); return }
            entry.tap()
            app.buttons[button].firstMatch.tap()
            app.buttons["Save"].firstMatch.tap()
            let changed = expectation(for: NSPredicate { _, _ in
                MainActor.assumeIsolated { (self.dayCalories(row) == before) == (button == "Fewer servings") }
            }, evaluatedWith: nil)
            wait(for: [changed], timeout: 10)
        }
    }

    /// Foods names the day it logs to and shows its totals beside the list on a display wider than tall.
    func testFoodsDayBesideList() async throws {
        try launch()
        app.buttons["Foods"].firstMatch.tap()
        let search = app.searchFields.firstMatch
        XCTAssertTrue(search.waitForExistence(timeout: 5))
        XCTAssertEqual(search.placeholderValue, "Search foods")
        let prompt = ("Search foods" as NSString).size(withAttributes: [.font: UIFont.preferredFont(forTextStyle: .body)])
        XCTAssertGreaterThan(search.frame.width, prompt.width, "The search prompt is cut off")
        XCTAssertTrue(app.staticTexts["Most logged"].waitForExistence(timeout: 10))
        let day = app.descendants(matching: .any)["foods-day"].firstMatch, calories = panel("Calories")
        guard isWide else {
            XCTAssertFalse(day.exists || calories.exists, "The day's summary shows without room for it")
            return
        }
        XCTAssertTrue(day.label.hasPrefix("Today"), "The summary does not name its day: \(day.label)")
        let plus = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Log ")).firstMatch
        XCTAssertLessThan(plus.frame.maxX, calories.frame.minX, "The summary is not beside the list")
        checkFoldIsClear("Foods")

        let before = calories.label, known = try await entryIDs()
        plus.tap()
        let changed = expectation(for: NSPredicate(format: "label != %@", before), evaluatedWith: calories)
        await fulfillment(of: [changed], timeout: 10)
        XCTAssertTrue(plus.isHittable, "Logging left Foods")
        // Leave the sample day as it was for the tests after this one.
        for id in try await entryIDs().subtracting(known) { _ = try await server("DELETE", "entries/\(id)") }
    }

    /// Settings and Daily Targets keep to a column that ends before the fold on a display wider than tall.
    func testFormsStayNarrow() throws {
        try launch()
        app.buttons["Settings"].firstMatch.tap()
        let link = app.buttons["Daily targets"].firstMatch
        XCTAssertTrue(link.waitForExistence(timeout: 5))
        if isWide {
            for cell in app.cells.allElementsBoundByIndex {
                XCTAssertLessThanOrEqual(cell.frame.width, 430)
                XCTAssertLessThan(cell.frame.maxX, foldBand.minX)
            }
            checkFoldIsClear("Settings")
        }
        link.tap()
        let fields = ["Protein", "Carbs", "Fat"].map { app.textFields[$0].firstMatch }
        XCTAssertTrue(fields[0].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["Save"].firstMatch.isHittable)
        if isWide {
            let form = fields.map(\.frame).reduce(fields[0].frame) { $0.union($1) }
            XCTAssertLessThanOrEqual(form.width, 430)
            XCTAssertLessThan(form.maxX, foldBand.minX)
            checkFoldIsClear("Daily Targets")
        }
    }

    /// Whether the display is wider than tall, as on an iPhone Duo open on its side. The app's own frame stays
    /// portrait there; its window turns.
    private var isWide: Bool {
        let screen = app.windows.firstMatch.frame
        return screen.width > screen.height
    }

    /// Has the script on the Mac put the Duo in a pose, and waits for the app to settle in it.
    private func pose(_ name: String) throws {
        let folder = URL(fileURLWithPath: try XCTUnwrap(ProcessInfo.processInfo.environment["REQ_DIR"]))
        let request = folder.appending(path: UUID().uuidString)
        // Renamed into place, so the script never reads half a request.
        try "pose \(name)".write(to: request.appendingPathExtension("tmp"), atomically: true, encoding: .utf8)
        try FileManager.default.moveItem(at: request.appendingPathExtension("tmp"), to: request.appendingPathExtension("req"))
        let answer = request.appendingPathExtension("ok").path
        let deadline = Date(timeIntervalSinceNow: 120)
        while !FileManager.default.fileExists(atPath: answer) {
            guard Date.now < deadline else { throw PoseTimeout(pose: name) }
            Thread.sleep(forTimeInterval: 0.1)
        }
        sleep(1)
    }

    private struct PoseTimeout: Error { var pose: String }

    /// The part of the log's scroll view that no bar covers above or below `row`.
    private func visibleLog(at row: CGRect) -> CGRect {
        var log = app.scrollViews.allElementsBoundByIndex.last?.frame ?? .zero
        // A bar down the side of an open Duo covers no rows.
        func covers(_ bar: XCUIElement) -> Bool {
            bar.exists && bar.frame.width > bar.frame.height && bar.frame.minX < row.maxX && bar.frame.maxX > row.minX
        }
        let title = app.navigationBars.firstMatch, tabs = app.tabBars.firstMatch
        let top = covers(title) ? max(log.minY, title.frame.maxY) : log.minY
        let bottom = covers(tabs) ? min(log.maxY, tabs.frame.minY) : log.maxY
        log.origin.y = top
        log.size.height = max(0, bottom - top)
        return log
    }

    /// When partly folded, no text, button or field may rest in the fold.
    private func checkFoldIsClear(_ screen: String) {
        guard ProcessInfo.processInfo.environment["LAYOUT_FOLDED"] != nil else { return }
        let fold = foldBand
        for item in [app.staticTexts, app.buttons, app.textFields, app.secureTextFields, app.searchFields].flatMap(\.allElementsBoundByIndex) {
            XCTAssertFalse(item.frame.intersects(fold), "\(item.label) rests in the fold on \(screen): \(item.frame)")
        }
    }

    /// A History row's day, "Yesterday" or "Tue, Dec 22", as the day's own title says it.
    private func dayTitle(_ row: XCUIElement) -> String { match("^(Yesterday|\\w+, \\w+ \\d+)", in: row) }

    /// The calories eaten in a History row, "1,584" from "1,584 / 2,355 kcal".
    private func dayCalories(_ row: XCUIElement) -> String { match("[\\d,]+(?= / [\\d,]+ kcal)", in: row) }

    private func match(_ pattern: String, in row: XCUIElement) -> String {
        let label = row.label
        return label.range(of: pattern, options: .regularExpression).map { String(label[$0]) } ?? "nothing like that in \(label)"
    }

    /// Logs small entries on today and deletes exactly those when the test ends, passed or failed.
    private func addTemporaryEntries(_ count: Int) async throws {
        for number in 1...count {
            let entry: [String: Any] = ["date": today, "name": "Test snack \(number)", "serving": "1 piece",
                                        "kcal": 10, "protein_g": 1, "carbs_g": 1, "fat_g": 0]
            let saved = try JSONSerialization.jsonObject(with: await server("POST", "entries", body: entry)) as? [String: Any]
            let id = try XCTUnwrap(saved?["id"] as? Int, "The server did not save a temporary entry")
            addTeardownBlock { @MainActor in _ = try await self.server("DELETE", "entries/\(id)") }
        }
    }

    /// The simulator's own day, which the server's timezone may not share.
    private var today: String {
        let format = DateFormatter()
        format.locale = Locale(identifier: "en_US_POSIX")
        format.dateFormat = "yyyy-MM-dd"
        return format.string(from: .now)
    }

    private func entryIDs() async throws -> Set<Int> {
        let day = try JSONSerialization.jsonObject(with: await server("GET", "day?date=\(today)")) as? [String: Any]
        return Set((day?["entries"] as? [[String: Any]] ?? []).compactMap { $0["id"] as? Int })
    }

    private func server(_ method: String, _ path: String, body: [String: Any]? = nil) async throws -> Data {
        let env = ProcessInfo.processInfo.environment
        var request = URLRequest(url: URL(string: "\(env["SCREENSHOT_SERVER_URL"]!)/api/\(path)")!)
        request.httpMethod = method
        request.setValue("Bearer \(env["SCREENSHOT_TOKEN"]!)", forHTTPHeaderField: "Authorization")
        if let body { request.httpBody = try JSONSerialization.data(withJSONObject: body) }
        return try await URLSession.shared.data(for: request).0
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

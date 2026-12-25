import CoreGraphics
import Testing
@testable import MacroTracker

/// The log keeps its rows in view between a layout with the summary above it and one without.
@Test func logPlaceFollowsItsRow() throws {
    let column: [Int: CGFloat] = [1: 460, 2: 540, 3: 620], pane: [Int: CGFloat] = [1: 100, 2: 160, 3: 220]
    let place = try #require(LogPlace(rows: column, top: 530))
    #expect(place == LogPlace(row: 2, offset: 10))
    #expect(place.top(rows: pane, maxTop: 500) == 150)
    #expect(place.top(rows: column, maxTop: 700) == 530)
    // As far as a short log goes, and never above its top.
    #expect(place.top(rows: pane, maxTop: 90) == 90)
    #expect(place.top(rows: pane, maxTop: -40) == 0)
    #expect(LogPlace(row: 1, offset: 300).top(rows: pane, maxTop: 500) == 0)
    // Past the start of the last row, that row still marks the place.
    #expect(LogPlace(rows: column, top: 650) == LogPlace(row: 3, offset: -30))
    // At rest, or on another day, there is nothing to go back to.
    #expect(LogPlace(rows: column, top: 0) == nil)
    #expect(place.top(rows: [9: 100], maxTop: 500) == nil)
}

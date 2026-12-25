import Foundation
import Testing
@testable import MacroTracker

/// The placeholder for a pending day keeps the last day's shape and none of its values.
@Test func outlineKeepsShapeButNoValues() {
    let entry = Entry(id: 7, date: "2026-01-05", name: "Banh mi", serving: "1 sandwich", quantity: 2, kcal: 561,
                      protein_g: 24, carbs_g: 62, fat_g: 22, note: "secret", meal: .lunch, created_at: "")
    let targets = Macros(kcal: 2200, protein_g: 180, carbs_g: 220, fat_g: 70)
    let day = Day(date: "2026-01-05", targets: targets, totals: entry.eaten, remaining: nil, entries: [entry])
    let outline = day.outline
    #expect(outline.meals.map(\.meal) == [.lunch])
    #expect(outline.entries[0].name == "nnnn nn")
    #expect(outline.entries[0].note == nil)
    #expect(outline.entries[0].eaten.kcal != entry.eaten.kcal)
    #expect(outline.totals != day.totals)
    #expect(outline.date.isEmpty)

    let empty = Day(date: "2026-01-05", targets: nil, totals: .zero, remaining: nil, entries: []).outline
    #expect(empty.entries.isEmpty)
    #expect(empty.targets == nil)
}

/// An empty subtitle would drop its line from the bar and move the screen while a day loads.
@Test func subtitleKeepsItsLineWhileLoading() {
    #expect(!DayKey.subtitle("2026-01-05", entries: nil).isEmpty)
    #expect(DayKey.subtitle("2026-01-05", entries: 2) == "2 entries")
}

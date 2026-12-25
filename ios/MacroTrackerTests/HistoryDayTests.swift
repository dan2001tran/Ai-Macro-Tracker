import Testing
@testable import MacroTracker

/// Which day History shows beside its list or calendar.
@Test func historyShowsTheLatestDayUntilOneIsChosen() {
    let today = "2026-01-06"
    func day(_ date: String) -> DaySummary { DaySummary(date: date, count: 1, totals: .zero) }
    // The server lists days newest first.
    let logged = DaysResponse(targets: nil, days: [day("2026-01-05"), day("2026-01-02")], first: "2025-12-01")
    #expect(logged.dayToShow(chosen: nil, today: today) == "2026-01-05")
    #expect(logged.dayToShow(chosen: "2026-01-02", today: today) == "2026-01-02")
    // Deleting a day's last entry takes it off the list, but it stays on screen.
    #expect(logged.dayToShow(chosen: "2026-01-04", today: today) == "2026-01-04")

    let empty = DaysResponse(targets: nil, days: [], first: nil)
    #expect(empty.dayToShow(chosen: nil, today: today) == today)
}

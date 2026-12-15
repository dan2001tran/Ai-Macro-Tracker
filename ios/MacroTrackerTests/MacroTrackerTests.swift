import Foundation
import Testing
@testable import MacroTracker

@Test func decodesDayPayloadFromServer() throws {
    let json = """
    {"date":"2026-01-05","targets":{"kcal":2200,"protein_g":180,"carbs_g":220,"fat_g":70},
     "totals":{"kcal":873.5,"protein_g":63,"carbs_g":62,"fat_g":38.5},
     "remaining":{"kcal":1326.5,"protein_g":117,"carbs_g":158,"fat_g":31.5},
     "entries":[{"id":1,"date":"2026-01-05","name":"Banh mi, grilled pork","serving":"1 sandwich (~250g)",
       "quantity":1,"kcal":560,"protein_g":24,"carbs_g":62,"fat_g":22,"note":null,"created_at":"2026-01-05T20:01:02Z"}]}
    """
    let day = try JSONDecoder().decode(Day.self, from: Data(json.utf8))
    #expect(day.entries.count == 1)
    #expect(day.remaining?.kcal == 1326.5)
    #expect(day.entries[0].note == nil)
}

@Test func eatenScalesByQuantity() {
    let e = Entry(id: 1, date: "2026-01-05", name: "Chicken thighs", serving: "100g", quantity: 1.5,
                  kcal: 209, protein_g: 26, carbs_g: 0, fat_g: 11, note: nil, created_at: "")
    #expect(e.eaten.kcal == 313.5)
    #expect(e.eaten.protein_g == 39)
}

@Test func entryInputOmitsNilFields() throws {
    let input = EntryInput(name: "Pho", serving: "", quantity: 1, kcal: 450, protein_g: 30, carbs_g: 55, fat_g: 10, note: nil, date: nil)
    let data = try JSONEncoder().encode(input)
    let obj = try JSONSerialization.jsonObject(with: data) as! [String: Any]
    #expect(obj["note"] == nil)
    #expect(obj["date"] == nil)
    #expect(obj["kcal"] as? Double == 450)
}

@Test func caloriesFromMacros() {
    #expect(Macros.kcal(protein: 145, carbs: 240, fat: 75) == 2215)
    #expect(Macros.kcal(protein: 0, carbs: 0, fat: 0) == 0)
}

@Test func dayKeyRoundTrips() {
    let d = DayKey.date("2026-03-09")!
    #expect(DayKey.string(d) == "2026-03-09")
}

@Test @MainActor func apiRequiresHostAndToken() {
    let s = Settings()
    s.serverURL = "not a url"
    s.token = "x"
    #expect(API.fromSettings(s) == nil)
    s.serverURL = "https://macro-tracker.example.workers.dev"
    #expect(API.fromSettings(s) != nil)
    s.token = ""
    #expect(API.fromSettings(s) == nil)
}

@Test func standingFollowsTargetAndPace() {
    #expect(Standing.calories(eaten: 1424, target: 2300) == .onTrack)
    #expect(Standing.calories(eaten: 2400, target: 2300) == .over)
    #expect(Standing.calories(eaten: 2300, target: 2300) == .onTrack)
    #expect(Standing.calories(eaten: 2300.4, target: 2300) == .onTrack)
    #expect(Standing.protein(eaten: 96, target: 180, dayFraction: 0.95) == .behind)
    #expect(Standing.protein(eaten: 96, target: 180, dayFraction: 0.5) == .onTrack)
    // share 0.35; 0.35 + 0.15 == 0.5 exactly in Double, so this sits on the limit.
    #expect(Standing.protein(eaten: 63, target: 180, dayFraction: 0.5) == .onTrack)
    #expect(Standing.protein(eaten: 180, target: 180, dayFraction: 0.2) == .done)
    #expect(Standing.protein(eaten: 0, target: 0, dayFraction: 1) == .onTrack)
}

@Test func dayFractionIsOneForPastDaysAndClockBasedToday() {
    let cal = Calendar.current
    let noon = cal.date(bySettingHour: 12, minute: 0, second: 0, of: .now)!
    #expect(Standing.dayFraction(for: "2000-01-01", now: noon) == 1)
    #expect(Standing.dayFraction(for: "2999-01-01", now: noon) == 0)
    #expect(abs(Standing.dayFraction(for: DayKey.string(noon), now: noon) - 0.375) < 0.001)
    let beforeSix = cal.date(bySettingHour: 5, minute: 59, second: 0, of: .now)!
    #expect(Standing.dayFraction(for: DayKey.string(beforeSix), now: beforeSix) == 0)
    let afterTen = cal.date(bySettingHour: 22, minute: 30, second: 0, of: .now)!
    #expect(Standing.dayFraction(for: DayKey.string(afterTen), now: afterTen) == 1)
}

@Test func decodesDaysPayloadFromServer() throws {
    let json = """
    {"targets":{"kcal":2300,"protein_g":180,"carbs_g":240,"fat_g":75},
     "days":[{"date":"2026-02-03","count":2,"totals":{"kcal":500,"protein_g":10,"carbs_g":112.5,"fat_g":1.3}}],
     "first":"2025-11-20"}
    """
    let response = try JSONDecoder().decode(DaysResponse.self, from: Data(json.utf8))
    #expect(response.targets?.kcal == 2300)
    #expect(response.days.first?.id == "2026-02-03")
    #expect(response.days.first?.totals.carbs_g == 112.5)
    #expect(response.first == "2025-11-20")
    let none = try JSONDecoder().decode(DaysResponse.self, from: Data(#"{"targets":null,"days":[]}"#.utf8))
    #expect(none.targets == nil && none.days.isEmpty && none.first == nil)
}

@Test func dayKeysShiftAndName() {
    #expect(DayKey.shifted("2026-03-01", by: -1) == "2026-02-28")
    #expect(DayKey.shifted("2026-12-31", by: 1) == "2027-01-01")
    let today = DayKey.string(.now)
    #expect(DayKey.title(today) == "Today")
    #expect(DayKey.title(DayKey.shifted(today, by: -1)) == "Yesterday")
    #expect(DayKey.subtitle(today, entries: 1).hasSuffix("1 entry"))
}

@Test func daySummaryStandingPicksTheWorst() {
    let targets = Macros(kcal: 2300, protein_g: 180, carbs_g: 240, fat_g: 75)
    func day(_ kcal: Double, _ protein: Double) -> DaySummary {
        DaySummary(date: "2000-01-01", count: 1, totals: Macros(kcal: kcal, protein_g: protein, carbs_g: 0, fat_g: 0))
    }
    #expect(day(2000, 170).overallStanding(targets) == .onTrack)
    #expect(day(2000, 60).overallStanding(targets) == .behind)
    #expect(day(2600, 60).overallStanding(targets) == .over)
}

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

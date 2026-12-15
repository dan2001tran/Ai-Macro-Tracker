import Foundation

struct Macros: Codable, Equatable, Sendable {
    var kcal: Double
    var protein_g: Double
    var carbs_g: Double
    var fat_g: Double

    static let zero = Macros(kcal: 0, protein_g: 0, carbs_g: 0, fat_g: 0)

    /// Calories in grams of protein, carbs and fat: 4, 4 and 9 kcal a gram. Daily targets are worked out this way.
    static func kcal(protein: Double, carbs: Double, fat: Double) -> Double {
        protein * 4 + carbs * 4 + fat * 9
    }
}

struct Entry: Codable, Identifiable, Equatable, Sendable {
    var id: Int
    var date: String
    var name: String
    var serving: String
    var quantity: Double
    var kcal: Double
    var protein_g: Double
    var carbs_g: Double
    var fat_g: Double
    var note: String?
    var created_at: String

    /// Macros for what was actually eaten (per-serving values times quantity).
    var eaten: Macros {
        Macros(kcal: kcal * quantity, protein_g: protein_g * quantity, carbs_g: carbs_g * quantity, fat_g: fat_g * quantity)
    }
}

struct Day: Codable, Equatable, Sendable {
    var date: String
    var targets: Macros?
    var totals: Macros
    var remaining: Macros?
    var entries: [Entry]
}

/// One logged day in a range from GET /api/days: its totals and how many entries it has.
struct DaySummary: Codable, Identifiable, Equatable, Sendable {
    var date: String
    var count: Int
    var totals: Macros

    var id: String { date }
}

/// GET /api/days: days with entries in the range, newest first, plus the current targets.
struct DaysResponse: Codable, Equatable, Sendable {
    var targets: Macros?
    var days: [DaySummary]
    /// The earliest day anything was logged, in or out of range; nil when nothing has been logged.
    var first: String?
}

struct SavedFood: Codable, Identifiable, Equatable, Sendable {
    var name: String
    var serving: String
    var kcal: Double
    var protein_g: Double
    var carbs_g: Double
    var fat_g: Double
    var times: Int
    var last_date: String

    var id: String { name.lowercased() + "|" + serving.lowercased() }
}

/// Body of POST /api/entries and PATCH /api/entries/:id. Optional fields are omitted when nil.
struct EntryInput: Codable, Equatable, Sendable {
    var name: String
    var serving: String
    var quantity: Double
    var kcal: Double
    var protein_g: Double
    var carbs_g: Double
    var fat_g: Double
    var note: String?
    var date: String?
}

enum DayKey {
    static let formatter: DateFormatter = {
        let f = DateFormatter()
        f.calendar = Calendar(identifier: .gregorian)
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd"
        return f
    }()

    static func string(_ date: Date) -> String { formatter.string(from: date) }
    static func date(_ s: String) -> Date? { formatter.date(from: s) }

    static func shifted(_ s: String, by days: Int, calendar: Calendar = .current) -> String {
        guard let d = date(s), let shifted = calendar.date(byAdding: .day, value: days, to: d) else { return s }
        return string(shifted)
    }

    /// "Today", "Yesterday", "Tomorrow", otherwise "Mon, Dec 14".
    static func title(_ s: String, calendar: Calendar = .current) -> String {
        guard let d = date(s) else { return s }
        if calendar.isDateInToday(d) { return "Today" }
        if calendar.isDateInYesterday(d) { return "Yesterday" }
        if calendar.isDateInTomorrow(d) { return "Tomorrow" }
        return shortDate(d)
    }

    /// Navigation subtitle for a day: the date when the title is a relative word, and the entry count once known.
    static func subtitle(_ s: String, entries: Int?, calendar: Calendar = .current) -> String {
        guard let d = date(s) else { return "" }
        let count = entries.map { "\($0) \($0 == 1 ? "entry" : "entries")" }
        if title(s, calendar: calendar) == shortDate(d) { return count ?? "" }
        return [shortDate(d), count].compactMap { $0 }.joined(separator: " · ")
    }

    private static func shortDate(_ d: Date) -> String {
        d.formatted(.dateTime.weekday(.abbreviated).month(.abbreviated).day())
    }
}

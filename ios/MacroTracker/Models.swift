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
    /// Nil from a server that predates the meal column; read `group` instead.
    var meal: Meal? = nil
    var created_at: String

    /// The meal this entry is listed under: the stored one, else worked out from when it was logged.
    var group: Meal {
        meal ?? (try? Date(created_at, strategy: .iso8601)).map { Meal.at($0) } ?? .snack
    }

    /// Macros for what was actually eaten (per-serving values times quantity).
    var eaten: Macros {
        Macros(kcal: kcal * quantity, protein_g: protein_g * quantity, carbs_g: carbs_g * quantity, fat_g: fat_g * quantity)
    }
}

/// Which meal an entry belongs to, in the order a day is listed.
enum Meal: String, Codable, CaseIterable, Identifiable, Sendable {
    case breakfast, lunch, dinner, snack

    var id: Self { self }

    var title: String {
        switch self {
        case .breakfast: "Breakfast"
        case .lunch: "Lunch"
        case .dinner: "Dinner"
        case .snack: "Snacks"
        }
    }

    /// The meal for a time of day, with the server's cut-offs: before 11, 16 and 21, then snacks.
    static func at(_ date: Date = .now, calendar: Calendar = .current) -> Meal {
        let hour = calendar.component(.hour, from: date)
        return hour < 11 ? .breakfast : hour < 16 ? .lunch : hour < 21 ? .dinner : .snack
    }

    /// An unknown value from a newer server lists as a snack rather than failing the whole day.
    init(from decoder: Decoder) throws {
        self = Meal(rawValue: try decoder.singleValueContainer().decode(String.self)) ?? .snack
    }
}

/// One meal's entries on a day, in server order, with what they add up to.
struct MealGroup: Identifiable, Equatable {
    var meal: Meal
    var entries: [Entry]

    var id: Meal { meal }

    var totals: Macros {
        entries.map(\.eaten).reduce(.zero) {
            Macros(kcal: $0.kcal + $1.kcal, protein_g: $0.protein_g + $1.protein_g,
                   carbs_g: $0.carbs_g + $1.carbs_g, fat_g: $0.fat_g + $1.fat_g)
        }
    }
}

struct Day: Codable, Equatable, Sendable {
    var date: String
    var targets: Macros?
    var totals: Macros
    var remaining: Macros?
    var entries: [Entry]

    /// The day's entries by meal, Breakfast to Snacks, leaving out meals with nothing logged.
    var meals: [MealGroup] {
        Meal.allCases.compactMap { meal in
            let entries = entries.filter { $0.group == meal }
            return entries.isEmpty ? nil : MealGroup(meal: meal, entries: entries)
        }
    }
}

extension Day {
    /// This day's shape with none of its values, so the cards hold their places while another day loads.
    /// Letters and figures are stand-ins: nothing here may be shown or read as real.
    var outline: Day {
        Day(date: "", targets: targets, totals: .outline, remaining: nil, entries: entries.map(\.outline))
    }

    /// The shape to use before any day has loaded.
    static let outline = Day(date: "", targets: .outline, totals: .outline, remaining: nil, entries: (1...3).map {
        Entry(id: -$0, date: "", name: "nnnnnnnnnnnn", serving: "nnnnnnnn", quantity: 1, kcal: 100, protein_g: 10,
              carbs_g: 10, fat_g: 10, note: nil, meal: .breakfast, created_at: "")
    })
}

private extension Macros {
    static let outline = Macros(kcal: 1000, protein_g: 100, carbs_g: 100, fat_g: 10)
}

private extension Entry {
    var outline: Entry {
        // Spaces stay, so a name that wraps still takes the same number of lines.
        func masked(_ text: String) -> String { String(text.map { $0 == " " ? " " : "n" }) }
        return Entry(id: id, date: "", name: masked(name), serving: masked(serving), quantity: 1, kcal: 100, protein_g: 10,
                     carbs_g: 10, fat_g: 10, note: nil, meal: group, created_at: "")
    }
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

    /// The day beside the list when there is room for both: the chosen one, else the latest logged. With
    /// nothing logged it is today, which offers Add Food.
    func dayToShow(chosen: String?, today: String) -> String {
        chosen ?? days.first?.date ?? today
    }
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
    var meal: Meal? = nil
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
    /// Never empty, because the bar drops an empty line and everything under it would move while a day loads.
    static func subtitle(_ s: String, entries: Int?, calendar: Calendar = .current) -> String {
        guard let d = date(s) else { return "" }
        let count = entries.map { "\($0) \($0 == 1 ? "entry" : "entries")" }
        if title(s, calendar: calendar) == shortDate(d) { return count ?? "\u{00A0}" }
        return [shortDate(d), count].compactMap { $0 }.joined(separator: " · ")
    }

    private static func shortDate(_ d: Date) -> String {
        d.formatted(.dateTime.weekday(.abbreviated).month(.abbreviated).day())
    }
}

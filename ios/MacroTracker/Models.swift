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
}

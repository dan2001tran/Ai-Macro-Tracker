import Foundation
import Observation

/// The one piece of shared state: which day is showing and what the server said about it.
@Observable @MainActor
final class AppModel {
    var api: API?
    var date = DayKey.string(.now)
    var day: Day?
    var error: String?
    var isLoading = false

    func load() async {
        guard let api else { return }
        isLoading = true
        defer { isLoading = false }
        do {
            day = try await api.day(date)
            error = nil
        } catch {
            self.error = error.localizedDescription
        }
    }

    func shift(days: Int) {
        guard let d = DayKey.date(date) else { return }
        date = DayKey.string(Calendar.current.date(byAdding: .day, value: days, to: d) ?? d)
        day = nil
        Task { await load() }
    }

    /// Runs a server write, then reloads the day. Returns the error message to show, if any.
    func perform(_ work: @Sendable (API) async throws -> Void) async -> String? {
        guard let api else { return APIError.notConfigured.localizedDescription }
        do {
            try await work(api)
            await load()
            return nil
        } catch {
            return error.localizedDescription
        }
    }

    var dateTitle: String {
        guard let d = DayKey.date(date) else { return date }
        if Calendar.current.isDateInToday(d) { return "Today" }
        if Calendar.current.isDateInYesterday(d) { return "Yesterday" }
        if Calendar.current.isDateInTomorrow(d) { return "Tomorrow" }
        return d.formatted(.dateTime.weekday(.abbreviated).month(.abbreviated).day())
    }
}

extension Double {
    /// "1,433" for calories, "38.5" for grams: whole numbers drop the decimal.
    var macroText: String { formatted(.number.precision(.fractionLength(0...1))) }
    var kcalText: String { formatted(.number.precision(.fractionLength(0))) }
}

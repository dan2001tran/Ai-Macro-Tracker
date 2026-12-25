import Foundation
import Observation

/// The one piece of shared state: which day is showing and what the server said about it.
@Observable @MainActor
final class AppModel {
    var api: API?
    var date = DayKey.string(.now)
    /// What the server last said about `date`. Nil until it answers, never another day's.
    var day: Day?
    var error: String?
    /// The shape of the last day shown, for DayContent to hold its place with while `day` is nil.
    private(set) var outline = Day.outline
    private var loads = 0
    private var request: Task<Day, Error>?

    /// Fetches the selected day. Only the newest request for the date still selected may change what shows.
    func load() async {
        guard let api else { error = APIError.notConfigured.localizedDescription; return }
        loads += 1
        let load = loads, date = date
        if day == nil { error = nil }
        // In its own task, so a cancelled pull to refresh can't leave the day waiting for a reply it dropped.
        request?.cancel()
        let request = Task { try await api.day(date) }
        self.request = request
        let result = await request.result
        guard load == loads, date == self.date else { return }
        switch result {
        case .success(let loaded):
            day = loaded
            outline = loaded.outline
            error = nil
        case .failure(let failure):
            error = failure.localizedDescription
        }
    }

    func shift(days: Int) {
        date = DayKey.shifted(date, by: days)
        day = nil
        error = nil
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

    var dateTitle: String { DayKey.title(date) }
}

extension Double {
    /// "1,433" for calories, "38.5" for grams: whole numbers drop the decimal.
    var macroText: String { formatted(.number.precision(.fractionLength(0...1))) }
    var kcalText: String { formatted(.number.precision(.fractionLength(0))) }
}

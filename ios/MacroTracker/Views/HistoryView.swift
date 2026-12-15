import SwiftUI

/// Earlier days, as a list grouped by month or as a month calendar. The toggle at the top left switches
/// between them and the choice is remembered. Tapping a day opens it.
struct HistoryView: View {
    enum Mode: String, CaseIterable, IconToggleOption {
        case list, calendar
        var id: Self { self }
        var title: String { self == .list ? "List" : "Calendar" }
        var systemImage: String { self == .list ? "list.bullet" : "calendar" }
    }

    @Environment(AppModel.self) private var model
    @AppStorage("historyMode") private var mode: Mode = .list
    @State private var history: DaysResponse?
    @State private var error: String?
    @State private var from = DayKey.shifted(DayKey.string(.now), by: -59)
    @State private var reachedStart = false
    @State private var month = Date.now
    @State private var selected: String?

    private let calendar = Calendar.current
    private var today: String { DayKey.string(.now) }

    var body: some View {
        NavigationStack {
            Group {
                if let history {
                    ScrollView {
                        VStack(spacing: 12) {
                            switch mode {
                            case .list: list(history)
                            case .calendar: calendarMode(history)
                            }
                        }
                        .padding(.horizontal, 20)
                        .padding(.bottom, 20)
                    }
                    .refreshable { await load() }
                } else if let error {
                    LoadErrorView(title: "Can't load history", message: error) { await load() }
                } else {
                    ProgressView()
                }
            }
            .background(GlowBackground())
            .navigationTitle("History")
            .toolbar {
                ToolbarItem(placement: .topBarLeading) { IconToggle(selection: $mode) }
            }
            .navigationDestination(for: String.self) { DayDetailView(date: $0) }
            .task { await load() }
        }
    }

    // MARK: List

    @ViewBuilder
    private func list(_ history: DaysResponse) -> some View {
        let past = history.days.filter { $0.date < today }
        if past.isEmpty {
            ContentUnavailableView("No earlier days", systemImage: "calendar",
                                   description: Text("Days you log show up here once they're over."))
        }
        ForEach(months(past)) { group in
            FormSection {
                CaptionRow(group.title) { Text("avg \(average(group.days).kcalText) kcal") }
                ForEach(group.days) { day in
                    NavigationLink(value: day.date) { DaySummaryRow(day: day, targets: history.targets) }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("day-row")
                }
            }
        }
        if !reachedStart && !past.isEmpty {
            Button("Show Earlier Days") { Task { await extend() } }
                .font(.subheadline)
                .padding(.vertical, 8)
        }
    }

    private struct MonthGroup: Identifiable {
        var title: String
        var days: [DaySummary]
        var id: String { title }
    }

    private func months(_ days: [DaySummary]) -> [MonthGroup] {
        var groups: [MonthGroup] = []
        for day in days {
            let title = DayKey.date(day.date)?.formatted(.dateTime.month(.wide).year()) ?? ""
            if groups.last?.title == title {
                groups[groups.count - 1].days.append(day)
            } else {
                groups.append(MonthGroup(title: title, days: [day]))
            }
        }
        return groups
    }

    private func average(_ days: [DaySummary]) -> Double {
        days.isEmpty ? 0 : days.map(\.totals.kcal).reduce(0, +) / Double(days.count)
    }

    // MARK: Calendar

    @ViewBuilder
    private func calendarMode(_ history: DaysResponse) -> some View {
        let marks = Dictionary(history.days.map { day in
            (day.date, history.targets.map(day.overallStanding) ?? .onTrack)
        }, uniquingKeysWith: { first, _ in first })
        VStack(spacing: 12) {
            HStack {
                Text(month.formatted(.dateTime.month(.wide).year())).font(.headline)
                Spacer()
                Button("Previous month", systemImage: "chevron.left") { Task { await moveMonth(by: -1) } }
                    .labelStyle(.iconOnly)
                Button("Next month", systemImage: "chevron.right") { Task { await moveMonth(by: 1) } }
                    .labelStyle(.iconOnly)
                    .disabled(calendar.isDate(month, equalTo: .now, toGranularity: .month))
            }
            .padding(.horizontal, 4)
            MonthCalendar(month: month, marks: marks, selection: $selected, calendar: calendar)
            if history.targets != nil {
                HStack(spacing: 14) {
                    legend(.onTrack, "On track")
                    legend(.behind, "Protein behind")
                    legend(.over, "Over")
                }
                .font(.caption2)
                .foregroundStyle(.secondary)
            }
        }
        .padding(16)
        .glassCard()
        if let key = selected ?? defaultSelection(history), let day = history.days.first(where: { $0.date == key }) {
            FormSection {
                NavigationLink(value: day.date) { DaySummaryRow(day: day, targets: history.targets) }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("day-row")
            }
        } else if let key = selected {
            FormSection {
                NavigationLink(value: key) {
                    CaptionRow(DayKey.title(key)) { Text("Nothing logged") }
                }
                .buttonStyle(.plain)
            }
        }
    }

    private func legend(_ standing: Standing, _ text: String) -> some View {
        HStack(spacing: 5) {
            Circle().fill(standing.tint).frame(width: 6, height: 6)
            Text(text)
        }
    }

    /// The most recent logged day in the month showing.
    private func defaultSelection(_ history: DaysResponse) -> String? {
        history.days.first { day in
            DayKey.date(day.date).map { calendar.isDate($0, equalTo: month, toGranularity: .month) } ?? false
        }?.date
    }

    private func moveMonth(by months: Int) async {
        guard let next = calendar.date(byAdding: .month, value: months, to: month) else { return }
        month = next
        selected = nil
        let start = calendar.dateInterval(of: .month, for: next)?.start ?? next
        if DayKey.string(start) < from {
            from = DayKey.string(start)
            await load()
        }
    }

    // MARK: Loading

    private func load() async {
        guard let api = model.api else { error = APIError.notConfigured.localizedDescription; return }
        do {
            history = try await api.days(from: from, to: today)
            error = nil
        } catch {
            self.error = error.localizedDescription
        }
    }

    private func extend() async {
        let before = history?.days.count ?? 0
        from = DayKey.shifted(from, by: -60)
        await load()
        if (history?.days.count ?? 0) == before { reachedStart = true }
    }
}

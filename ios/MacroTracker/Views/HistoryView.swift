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
    /// Where `history` starts, which lags `from` while older days load.
    @State private var loadedFrom = ""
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
                            if let error {
                                FormSection {
                                    LoadErrorView(title: "Can't refresh, so days may be missing", message: error) { await load() }
                                }
                            }
                            switch mode {
                            case .list: list(history)
                            case .calendar: calendarMode(history)
                            }
                        }
                        .screenMargin()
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
                    .sharedBackgroundVisibility(.hidden)
            }
            .navigationDestination(for: String.self) { DayDetailView(date: $0) }
            .task { await load() }
        }
    }

    // MARK: List

    @ViewBuilder
    private func list(_ history: DaysResponse) -> some View {
        let past = history.days.filter { $0.date < today }
        // Older days exist when the earliest logged day is before the loaded range, even after an empty stretch.
        let hasEarlier = history.first.map { $0 < loadedFrom } ?? false
        if past.isEmpty && !hasEarlier {
            ContentUnavailableView("No earlier days", systemImage: "calendar",
                                   description: Text("Days you log show up here once they're over."))
        }
        ForEach(months(past)) { group in
            VStack(spacing: 10) {
                CaptionRow(group.title, loose: true) { Text("avg \(average(group.days).kcalText) kcal") }
                ForEach(group.days) { day in dayCard(day, targets: history.targets) }
            }
        }
        if hasEarlier {
            FormButton("Show Earlier Days") { Task { await extend() } }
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
                HStack(spacing: 0) {
                    monthArrow("Previous month", "chevron.left", by: -1)
                    monthArrow("Next month", "chevron.right", by: 1)
                        .disabled(calendar.isDate(month, equalTo: .now, toGranularity: .month))
                }
                // The tap areas reach into the card's own padding, so the row keeps its height and edge.
                .padding(.vertical, -12)
                .padding(.trailing, -16)
            }
            .padding(.horizontal, 4)
            MonthCalendar(month: month, marks: marks, loadedFrom: loadedFrom, selection: $selected, calendar: calendar)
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
            dayCard(day, targets: history.targets)
        } else if let key = selected {
            NavigationLink(value: key) {
                CaptionRow(DayKey.title(key)) { Text("Nothing logged") }
            }
            .buttonStyle(.plain)
            .glassCard()
        }
    }

    /// One day as its own raised glass card that opens the day.
    private func dayCard(_ day: DaySummary, targets: Macros?) -> some View {
        NavigationLink(value: day.date) { DaySummaryRow(day: day, targets: targets) }
            .buttonStyle(.plain)
            .accessibilityIdentifier("day-row")
            .glassCard()
    }

    private func monthArrow(_ title: String, _ systemImage: String, by months: Int) -> some View {
        Button { Task { await moveMonth(by: months) } } label: {
            Image(systemName: systemImage)
                .frame(minWidth: 44, minHeight: 44)
                .contentShape(.rect)
        }
        .accessibilityLabel(title)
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
        let from = from
        do {
            let loaded = try await api.days(from: from, to: today)
            // A late reply for a shorter range would drop the months loaded since.
            guard from == self.from else { return }
            history = loaded
            loadedFrom = from
            error = nil
        } catch {
            // Opening a day cancels this screen's load; it runs again on the way back.
            if Task.isCancelled || from != self.from { return }
            self.error = error.localizedDescription
        }
    }

    private func extend() async {
        from = DayKey.shifted(from, by: -60)
        await load()
    }
}

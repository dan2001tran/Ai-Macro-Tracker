import SwiftUI

/// Earlier days, as a list grouped by month or as a month calendar. The toggle at the top left switches
/// between them and the choice is remembered. Tapping a day opens it: beside the list on an iPhone Duo open on
/// its side, on top of it with Back everywhere else.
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
    /// The day picked in the list or calendar. It stays picked while the split changes shape.
    @State private var chosen: String?
    /// The day tapped in the calendar for the month showing, whose card is under it on a phone.
    @State private var picked: String?
    /// Which side shows when there is room for one: the list, or the chosen day over it.
    @State private var column = NavigationSplitViewColumn.sidebar
    @State private var columns = NavigationSplitViewVisibility.all
    @State private var twoColumns = false
    @State private var editing: EntryEditorView.Mode?
    /// Counts the edits made here. Each one reloads both the list and the day.
    @State private var revision = 0
    @State private var loads = 0
    @Environment(\.horizontalSizeClass) private var width

    private let calendar = Calendar.current
    private var today: String { DayKey.string(.now) }

    /// The day in the pane. Nil until History has loaded, unless one was picked.
    private var shownDay: String? { history?.dayToShow(chosen: chosen, today: today) ?? chosen }

    var body: some View {
        NavigationSplitView(columnVisibility: $columns, preferredCompactColumn: $column) {
            browser
                .toolbar(removing: .sidebarToggle)
                // At 400, a calendar day is about 47 points wide. With no maximum, the system can still move
                // the divide to the fold.
                .navigationSplitViewColumnWidth(min: 380, ideal: 400)
        } detail: {
            NavigationStack {
                if let shownDay {
                    DayDetailView(date: shownDay, revision: revision, editing: $editing, onEdited: edited, onCovered: { open(shownDay) })
                } else {
                    GlowBackground()
                }
            }
            // A new day starts afresh, so it never shows the last one's entries or a screen opened from it.
            .id(shownDay)
        }
        .navigationSplitViewStyle(.balanced)
        // Upright, two columns would be too narrow, and the system would hide the list by default.
        .environment(\.horizontalSizeClass, twoColumns ? width : .compact)
        .tracksTwoColumns($twoColumns)
        // There is no button to bring the list back, so a swipe can't be allowed to put it away.
        .onChange(of: columns) { columns = .all }
        .onChange(of: column) { if column == .sidebar { Task { await load() } } }
        // Folding now has to show the day behind the sheet, even if it was only there by default.
        .onChange(of: editing?.id) { if editing != nil, let shownDay { open(shownDay) } }
        .sheet(item: $editing, onDismiss: edited) { mode in EntryEditorView(mode: mode) }
        .task(id: revision) { await load() }
    }

    private var browser: some View {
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
                    // Beside the day, the system bar is at the far side of the display, so it leaves no room here.
                    .screenMargin(twoColumns ? .leading : .horizontal)
                    .padding(.trailing, twoColumns ? 20 : 0)
                    .padding(.bottom, 20)
                }
                .refreshable { await load() }
            } else if let error {
                LoadErrorView(title: "Can't load history", message: error) { await load() }
            } else {
                ProgressView().frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .background(GlowBackground())
        .navigationTitle("History")
        .toolbar {
            ToolbarItem(placement: .topBarLeading) { IconToggle(selection: $mode) }
                .sharedBackgroundVisibility(.hidden)
        }
    }

    private func open(_ day: String) {
        chosen = day
        column = .detail
    }

    private func edited() {
        // Picks a day that was only showing by default, or deleting its last entry would swap it for another.
        // It must not open it: a slow delete can finish after going back to the list.
        if twoColumns { chosen = shownDay }
        revision += 1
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
        let selection = Binding { twoColumns ? shownDay : picked } set: { day in
            picked = day
            chosen = day
            if twoColumns { column = .detail }
        }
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
            MonthCalendar(month: month, marks: marks, loadedFrom: loadedFrom, selection: selection, calendar: calendar)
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
        // Beside the day itself, its card would only repeat it.
        if twoColumns {
            EmptyView()
        } else if let key = picked ?? defaultSelection(history), let day = history.days.first(where: { $0.date == key }) {
            dayCard(day, targets: history.targets)
        } else if let key = picked {
            Button { open(key) } label: {
                CaptionRow(DayKey.title(key)) { Text("Nothing logged") }
            }
            .buttonStyle(.plain)
            .glassCard()
        }
    }

    /// One day as its own raised glass card that opens the day, marked while that day is beside it.
    private func dayCard(_ day: DaySummary, targets: Macros?) -> some View {
        let isShown = twoColumns && day.date == shownDay
        return Button {
            open(day.date)
            // The calendar would otherwise open on another month than the day beside it.
            if twoColumns, let date = DayKey.date(day.date) {
                picked = day.date
                month = date
            }
        } label: { DaySummaryRow(day: day, targets: targets) }
            .buttonStyle(.plain)
            .accessibilityIdentifier("day-row")
            .accessibilityAddTraits(isShown ? .isSelected : [])
            .glassCard()
            .accentEdge(isShown)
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
            StandingDot(standing: standing, size: 6)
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
        picked = nil
        let start = calendar.dateInterval(of: .month, for: next)?.start ?? next
        if DayKey.string(start) < from {
            from = DayKey.string(start)
            await load()
        }
    }

    // MARK: Loading

    private func load() async {
        guard let api = model.api else { error = APIError.notConfigured.localizedDescription; return }
        loads += 1
        let load = loads, from = from
        do {
            let loaded = try await api.days(from: from, to: today)
            // A late reply could drop the months loaded since, or bring back totals from before an edit.
            guard load == loads else { return }
            history = loaded
            loadedFrom = from
            error = nil
        } catch {
            // Leaving this screen cancels its load; it runs again on the way back.
            if Task.isCancelled || load != loads { return }
            self.error = error.localizedDescription
        }
    }

    private func extend() async {
        from = DayKey.shifted(from, by: -60)
        await load()
    }
}

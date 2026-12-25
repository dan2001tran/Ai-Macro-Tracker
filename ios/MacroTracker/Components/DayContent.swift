import SwiftUI

/// One day's totals and the entries logged on it. Today shows it for the selected day and History
/// opens it for an earlier one, so both screens stay identical. It scrolls by itself; the caller adds
/// `refreshable` and owns the sheets and alerts.
/// It stays on screen while a day loads: with `day` nil the cards and labels hold their places, taking
/// their shape from `outline`, and only the values are missing. A failed load says so in the log.
struct DayContent: View {
    var date: String
    var day: Day?
    var error: String?
    var outline: Day
    var onRetry: @MainActor () async -> Void
    /// Opens Daily Targets. The caller owns the push, so folding an iPhone Duo can't close it.
    var onSetTargets: () -> Void
    var onAdd: () -> Void
    var onEdit: (Entry) -> Void
    var onDelete: (Entry) -> Void
    /// Whether the load has taken long enough to show placeholder bars. Quicker ones only leave a gap.
    @State private var slow = false

    var body: some View {
        let shown = day ?? outline
        DayPanes(day: date) {
            DayTotals(date: date, day: day, outline: outline, isLoading: isLoading, onSetTargets: onSetTargets)
        } secondary: {
            if let error { DayErrorCard(hasDay: day != nil, message: error, retry: onRetry) }
            if day != nil || error == nil {
                log(shown)
                    .disabled(day == nil)
                    // Disabling a button leaves its context menu, and these rows aren't this day's.
                    .allowsHitTesting(day != nil)
                    .accessibilityHidden(day == nil)
            }
        }
        .environment(\.dayValues, day != nil ? .loaded : slow && isLoading ? .bars : .blank)
        .task(id: LoadState(date: date, isLoading: isLoading, error: error)) { await follow() }
    }

    private var isLoading: Bool { day == nil && error == nil }

    @ViewBuilder
    private func log(_ shown: Day) -> some View {
        if shown.entries.isEmpty {
            FormSection {
                CaptionRow("Logged") { Text("\(shown.totals.kcal.kcalText) kcal").pendingValue() }
                ContentUnavailableView {
                    Label("Nothing logged yet", systemImage: "fork.knife")
                } description: {
                    Text("Tell Claude what you ate, or add it here.")
                } actions: {
                    FormButton("Add Food", action: onAdd)
                }
                // Not known to be empty until the day has loaded.
                .pendingValue(bar: false)
                .overlay { if slow && isLoading { ProgressView() } }
            }
        } else {
            CaptionRow("Logged", loose: true) { Text("\(shown.totals.kcal.kcalText) kcal").pendingValue() }
            ForEach(shown.meals) { group in
                FormSection {
                    CaptionRow(group.meal.title) {
                        Text("\(group.totals.kcal.kcalText) · \(group.totals.protein_g.macroText)P")
                    }
                    .pendingValue()
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("\(group.meal.title), \(group.totals.kcal.kcalText) calories, \(group.totals.protein_g.macroText) grams protein")
                    .accessibilityAddTraits(.isHeader)
                    ForEach(group.entries) { entry in
                        Button { onEdit(entry) } label: { EntryRow(entry: entry).pendingValue() }
                            .buttonStyle(.plain)
                            .logRow(entry.id)
                            .contextMenu {
                                Button("Delete", systemImage: "trash", role: .destructive) { onDelete(entry) }
                            }
                    }
                }
            }
        }
    }

    private struct LoadState: Equatable {
        var date: String
        var isLoading: Bool
        var error: String?
    }

    /// Brings in the placeholder bars when a load is slow, and tells VoiceOver how it is going.
    private func follow() async {
        if isLoading {
            try? await Task.sleep(for: .milliseconds(300))
            if Task.isCancelled { return }
            slow = true
            announce("Loading \(DayKey.title(date))")
        } else {
            if let error {
                announce("\(day == nil ? "Can't load" : "Can't refresh") \(DayKey.title(date)). \(error)")
            } else if slow {
                announce("\(DayKey.title(date)) loaded")
            }
            slow = false
        }
    }

    private func announce(_ text: String) { AccessibilityNotification.Announcement(text).post() }
}

/// A day's summary, or its bare totals without targets. It holds its place, taking its shape from `outline`,
/// while `day` is nil. Set `dayValues` around it to say how the missing values are drawn.
struct DayTotals: View {
    var date: String
    var day: Day?
    var outline: Day
    var isLoading: Bool
    var onSetTargets: () -> Void

    var body: some View {
        let shown = day ?? outline
        Group {
            if let targets = shown.targets {
                SummaryPanel(date: date, totals: shown.totals, targets: targets)
            } else {
                TotalsCard(totals: shown.totals, onSetTargets: onSetTargets)
            }
        }
        // Setting targets starts from the loaded ones, so its link waits for them.
        .disabled(day == nil)
        .accessibilityHidden(day == nil)
        .overlay {
            if isLoading {
                Color.clear
                    .allowsHitTesting(false)
                    .accessibilityElement()
                    .accessibilityLabel("Loading \(DayKey.title(date))")
            }
        }
    }
}

/// A day's failed load as a card, with a retry. `hasDay` says whether older figures are still showing.
struct DayErrorCard: View {
    var hasDay: Bool
    var message: String
    var retry: @MainActor () async -> Void

    var body: some View {
        FormSection {
            LoadErrorView(title: hasDay ? "Can't refresh, so this may be out of date" : "Can't load this day",
                          message: message, retry: retry)
        }
    }
}

/// Totals when no daily targets are set yet, with the way to set them.
struct TotalsCard: View {
    var totals: Macros
    var onSetTargets: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("\(totals.kcal.kcalText) kcal")
                .font(.system(.largeTitle, design: .monospaced, weight: .medium))
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .pendingValue()
                .wholeLine()
            MacroSplit(totals)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .minimumScaleFactor(0.6)
                .pendingValue()
                .wholeLine()
            Button("Set daily targets", action: onSetTargets)
                .font(.subheadline)
                .wholeLine()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(18)
        .glassCard()
    }
}

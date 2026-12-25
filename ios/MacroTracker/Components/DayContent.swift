import SwiftUI

/// One day's totals and the entries logged on it. Today shows it for the selected day and History
/// opens it for an earlier one, so both screens stay identical. It scrolls by itself; the caller adds
/// `refreshable` and owns the sheets and alerts.
struct DayContent: View {
    var day: Day
    var onAdd: () -> Void
    var onEdit: (Entry) -> Void
    var onDelete: (Entry) -> Void

    var body: some View {
        DayPanes {
            if let targets = day.targets {
                SummaryPanel(date: day.date, totals: day.totals, targets: targets)
            } else {
                TotalsCard(totals: day.totals)
            }
        } log: {
            if day.entries.isEmpty {
                FormSection {
                    CaptionRow("Logged") { Text("\(day.totals.kcal.kcalText) kcal") }
                    ContentUnavailableView {
                        Label("Nothing logged yet", systemImage: "fork.knife")
                    } description: {
                        Text("Tell Claude what you ate, or add it here.")
                    } actions: {
                        FormButton("Add Food", action: onAdd)
                    }
                }
            } else {
                CaptionRow("Logged", loose: true) { Text("\(day.totals.kcal.kcalText) kcal") }
                ForEach(day.meals) { group in
                    FormSection {
                        CaptionRow(group.meal.title) {
                            Text("\(group.totals.kcal.kcalText) · \(group.totals.protein_g.macroText)P")
                        }
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel("\(group.meal.title), \(group.totals.kcal.kcalText) calories, \(group.totals.protein_g.macroText) grams protein")
                        .accessibilityAddTraits(.isHeader)
                        ForEach(group.entries) { entry in
                            Button { onEdit(entry) } label: { EntryRow(entry: entry) }
                                .buttonStyle(.plain)
                                .contextMenu {
                                    Button("Delete", systemImage: "trash", role: .destructive) { onDelete(entry) }
                                }
                        }
                    }
                }
            }
        }
    }
}

/// Totals when no daily targets are set yet, with the way to set them.
struct TotalsCard: View {
    var totals: Macros

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("\(totals.kcal.kcalText) kcal")
                .font(.system(.largeTitle, design: .monospaced, weight: .medium))
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .wholeLine()
            MacroSplit(totals)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .minimumScaleFactor(0.6)
                .wholeLine()
            NavigationLink("Set daily targets") { TargetsView() }
                .font(.subheadline)
                .wholeLine()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(18)
        .glassCard()
    }
}

import SwiftUI

/// One day's totals and the entries logged on it. Today shows it for the selected day and History
/// opens it for an earlier one, so both screens stay identical. The caller owns scrolling and padding.
struct DayContent: View {
    var day: Day
    var onAdd: () -> Void
    var onEdit: (Entry) -> Void
    var onDelete: (Entry) -> Void

    var body: some View {
        VStack(spacing: 12) {
            if let targets = day.targets {
                SummaryPanel(date: day.date, totals: day.totals, targets: targets)
            } else {
                TotalsCard(totals: day.totals)
            }
            FormSection {
                CaptionRow("Logged") { Text("\(day.totals.kcal.kcalText) kcal") }
                if day.entries.isEmpty {
                    ContentUnavailableView {
                        Label("Nothing logged yet", systemImage: "fork.knife")
                    } description: {
                        Text("Tell Claude what you ate, or add it here.")
                    } actions: {
                        FormButton("Add Food", action: onAdd)
                    }
                } else {
                    ForEach(day.entries) { entry in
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

/// Totals when no daily targets are set yet, with the way to set them.
struct TotalsCard: View {
    var totals: Macros

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("\(totals.kcal.kcalText) kcal")
                .font(.system(.largeTitle, design: .monospaced, weight: .medium))
            MacroSplit(totals)
                .font(.subheadline)
                .foregroundStyle(.secondary)
            NavigationLink("Set daily targets") { TargetsView() }
                .font(.subheadline)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(18)
        .glassCard()
    }
}

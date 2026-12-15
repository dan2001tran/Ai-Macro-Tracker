import SwiftUI

/// One day in a list: its name and entry count, calories and protein against their targets, and carbs
/// and fat beneath. A pill shows only when the day went over on calories or fell behind on protein.
struct DaySummaryRow: View {
    var day: DaySummary
    var targets: Macros?

    var body: some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(DayKey.title(day.date)).font(.subheadline.weight(.semibold))
                if let targets {
                    if day.calorieStanding(targets) == .over { StandingPill(standing: .over) }
                    if day.proteinStanding(targets) == .behind { StandingPill(standing: .behind, text: "Protein behind") }
                }
                Spacer(minLength: 0)
                Text(day.count == 1 ? "1 entry" : "\(day.count) entries")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            if let targets {
                HStack(alignment: .top, spacing: 16) {
                    TargetBar(eaten: day.totals.kcal.kcalText, target: "\(targets.kcal.kcalText) kcal",
                              fraction: targets.kcal > 0 ? day.totals.kcal / targets.kcal : 0)
                    TargetBar(eaten: day.totals.protein_g.macroText, target: "\(targets.protein_g.macroText) g P",
                              fraction: targets.protein_g > 0 ? day.totals.protein_g / targets.protein_g : 0)
                }
                Text("\(day.totals.carbs_g.macroText)C  \(day.totals.fat_g.macroText)F")
                    .font(.caption2.monospaced())
                    .foregroundStyle(.secondary)
            } else {
                HStack {
                    Text("\(day.totals.kcal.kcalText) kcal").monospaced()
                    Spacer()
                    MacroSplit(day.totals).foregroundStyle(.secondary)
                }
                .font(.footnote)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}

extension DaySummary {
    func calorieStanding(_ targets: Macros) -> Standing {
        .calories(eaten: totals.kcal, target: targets.kcal)
    }

    func proteinStanding(_ targets: Macros) -> Standing {
        .protein(eaten: totals.protein_g, target: targets.protein_g, dayFraction: Standing.dayFraction(for: date))
    }

    /// One standing for the whole day, for a calendar dot: over beats protein behind beats on track.
    func overallStanding(_ targets: Macros) -> Standing {
        if calorieStanding(targets) == .over { return .over }
        if proteinStanding(targets) == .behind { return .behind }
        return .onTrack
    }
}

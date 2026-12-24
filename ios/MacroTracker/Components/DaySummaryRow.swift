import SwiftUI

/// One day in a list: its name and entry count, calories and protein against their targets, and carbs
/// and fat beneath. A pill shows only when the day went over on calories or fell behind on protein.
struct DaySummaryRow: View {
    var day: DaySummary
    var targets: Macros?
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        // At accessibility sizes side-by-side parts truncate, so they stack, as on Today's summary.
        let stacked = dynamicTypeSize.isAccessibilitySize
        let figures = stacked ? AnyLayout(VStackLayout(alignment: .leading, spacing: 10))
                              : AnyLayout(HStackLayout(alignment: .top, spacing: 16))
        VStack(alignment: .leading, spacing: 9) {
            // Pills never wrap, so between default and accessibility sizes a full header stacks too.
            ViewThatFits(in: .horizontal) {
                if !stacked {
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        title
                        Spacer(minLength: 0)
                        count
                    }
                }
                VStack(alignment: .leading, spacing: 6) {
                    title
                    count
                }
            }
            if let targets {
                figures {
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

    @ViewBuilder
    private var title: some View {
        Text(DayKey.title(day.date)).font(.subheadline.weight(.semibold))
        if let targets {
            if day.calorieStanding(targets) == .over { StandingPill(standing: .over) }
            if day.proteinStanding(targets) == .behind { StandingPill(standing: .behind, text: "Protein behind") }
        }
    }

    private var count: some View {
        Text(day.count == 1 ? "1 entry" : "\(day.count) entries")
            .font(.caption)
            .foregroundStyle(.secondary)
            .lineLimit(1)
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

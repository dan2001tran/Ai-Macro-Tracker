import SwiftUI

/// Calories and protein side by side, each with its standing; carbs and fat as a quiet row beneath.
struct SummaryPanel: View {
    var date: String
    var totals: Macros
    var targets: Macros
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        VStack(spacing: 0) {
            if dynamicTypeSize.isAccessibilitySize {
                VStack(spacing: 0) {
                    calories
                    Divider()
                    protein
                }
            } else {
                HStack(spacing: 0) {
                    calories
                    Divider()
                    protein
                }
                .fixedSize(horizontal: false, vertical: true)
            }
            Divider()
            HStack(spacing: 0) {
                Minor(title: "Carbs", eaten: totals.carbs_g, target: targets.carbs_g)
                Divider()
                Minor(title: "Fat", eaten: totals.fat_g, target: targets.fat_g)
            }
            .fixedSize(horizontal: false, vertical: true)
        }
        .glassCard()
    }

    private var calories: some View {
        Stat(title: "Calories", unit: "kcal", eaten: totals.kcal, target: targets.kcal,
             standing: .calories(eaten: totals.kcal, target: targets.kcal))
    }

    private var protein: some View {
        Stat(title: "Protein", unit: "g", eaten: totals.protein_g, target: targets.protein_g,
             standing: .protein(eaten: totals.protein_g, target: targets.protein_g,
                                dayFraction: Standing.dayFraction(for: date)))
    }

    private struct Stat: View {
        var title: String
        var unit: String
        var eaten: Double
        var target: Double
        var standing: Standing

        var body: some View {
            let left = target - eaten
            VStack(alignment: .leading, spacing: 0) {
                HStack {
                    Text(title).font(.footnote).foregroundStyle(.secondary)
                    Spacer()
                    StandingPill(standing: standing)
                }
                HStack(alignment: .firstTextBaseline, spacing: 5) {
                    Text(unit == "kcal" ? abs(left).kcalText : abs(left).macroText)
                        .font(.system(.largeTitle, design: .monospaced, weight: .medium))
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                        .layoutPriority(1)
                    Text(left >= 0 ? "\(unit) left" : "\(unit) over")
                        .font(.caption.monospaced())
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                }
                .padding(.top, 12)
                Text(unit == "kcal" ? "\(eaten.kcalText) / \(target.kcalText)" : "\(eaten.macroText) / \(target.macroText)")
                    .font(.caption.monospaced())
                    .foregroundStyle(.secondary)
                    .padding(.top, 8)
                AccentLine(fraction: target > 0 ? eaten / target : 0)
                    .padding(.top, 12)
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .combine)
        }
    }

    private struct Minor: View {
        var title: String
        var eaten: Double
        var target: Double

        var body: some View {
            HStack {
                Text(title).foregroundStyle(.secondary)
                Spacer()
                Text("\(eaten.macroText) / \(target.macroText)").monospaced()
            }
            .font(.footnote)
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .accessibilityElement(children: .combine)
        }
    }
}

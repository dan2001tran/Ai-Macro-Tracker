import SwiftUI

/// Calories and protein side by side, each with its standing; carbs and fat as a quiet row beneath.
/// Parts that don't fit beside each other stack, and the cells of a row always do so together.
struct SummaryPanel: View {
    var date: String
    var totals: Macros
    var targets: Macros
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        VStack(spacing: 0) {
            let sideBySide = HStack(spacing: 0) {
                calories
                Divider()
                protein
            }
            .fixedSize(horizontal: false, vertical: true)
            if dynamicTypeSize.isAccessibilitySize {
                // Only an open iPhone Duo held upright has the width for both at these sizes.
                ViewThatFits(in: .horizontal) {
                    sideBySide
                    VStack(spacing: 0) {
                        calories
                        Divider()
                        protein
                    }
                }
            } else {
                sideBySide
            }
            Divider()
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 0) {
                    carbs.sharingWidth(with: fat)
                    Divider()
                    fat.sharingWidth(with: carbs)
                }
                .fixedSize(horizontal: false, vertical: true)
                VStack(spacing: 0) {
                    carbs
                    Divider()
                    fat
                }
                // The largest sizes: each figure under its title.
                VStack(spacing: 0) {
                    Minor(title: carbs.title, eaten: carbs.eaten, target: carbs.target, stacked: true)
                    Divider()
                    Minor(title: fat.title, eaten: fat.eaten, target: fat.target, stacked: true)
                }
            }
        }
        .glassCard()
    }

    private var calories: some View {
        Stat(header: caloriesHeader, peer: proteinHeader, unit: "kcal", eaten: totals.kcal, target: targets.kcal)
    }

    private var protein: some View {
        Stat(header: proteinHeader, peer: caloriesHeader, unit: "g", eaten: totals.protein_g, target: targets.protein_g)
    }

    private var caloriesHeader: Header {
        Header(title: "Calories", standing: .calories(eaten: totals.kcal, target: targets.kcal))
    }

    private var proteinHeader: Header {
        Header(title: "Protein", standing: .protein(eaten: totals.protein_g, target: targets.protein_g,
                                                    dayFraction: Standing.dayFraction(for: date)))
    }

    private var carbs: Minor { Minor(title: "Carbs", eaten: totals.carbs_g, target: targets.carbs_g) }
    private var fat: Minor { Minor(title: "Fat", eaten: totals.fat_g, target: targets.fat_g) }

    /// A figure's title with its standing at the far end.
    private struct Header: View {
        var title: String
        var standing: Standing

        var body: some View {
            HStack {
                titleText
                Spacer()
                StandingPill(standing: standing).pendingValue(bar: false)
            }
            .wholeLine()
        }

        var titleText: some View { Text(title).font(.footnote).foregroundStyle(.secondary) }
    }

    private struct Stat: View {
        var header: Header
        /// The neighbour's header. Both cells stack theirs when either doesn't fit, so the figures stay level.
        var peer: Header
        var unit: String
        var eaten: Double
        var target: Double
        @Environment(\.dayValues) private var dayValues

        var body: some View {
            let left = target - eaten
            VStack(alignment: .leading, spacing: 0) {
                ViewThatFits(in: .horizontal) {
                    header.sharingWidth(with: peer)
                    VStack(alignment: .leading, spacing: 4) {
                        header.titleText.wholeLine()
                        StandingPill(standing: header.standing).pendingValue(bar: false).wholeLine()
                    }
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
                .pendingValue()
                .wholeLine()
                .padding(.top, 12)
                Text(unit == "kcal" ? "\(eaten.kcalText) / \(target.kcalText)" : "\(eaten.macroText) / \(target.macroText)")
                    .font(.caption.monospaced())
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                    .pendingValue()
                    .wholeLine()
                    .padding(.top, 8)
                AccentLine(fraction: dayValues == .loaded && target > 0 ? eaten / target : 0)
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
        var stacked = false

        var body: some View {
            let layout = stacked ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4)) : AnyLayout(HStackLayout())
            layout {
                Text(title).foregroundStyle(.secondary).lineLimit(1).wholeLine()
                if !stacked { Spacer() }
                Text("\(eaten.macroText) / \(target.macroText)")
                    .monospaced()
                    .lineLimit(1)
                    .minimumScaleFactor(stacked ? 0.6 : 1)
                    .pendingValue()
                    .wholeLine()
            }
            .font(.footnote)
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .combine)
        }
    }
}

private extension View {
    /// Asks for the room the wider of this and `peer` needs, so `ViewThatFits` decides the same for both.
    func sharingWidth(with peer: some View) -> some View {
        ZStack {
            peer.hidden().accessibilityHidden(true)
            self
        }
    }
}

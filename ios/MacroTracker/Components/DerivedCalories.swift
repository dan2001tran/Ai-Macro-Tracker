import SwiftUI

/// Calories worked out from protein, carbs and fat, in the calorie tile's place but read-only: a dashed
/// edge, no pencil, a "From macros" tag and the sum underneath, so it never reads as a box to type in.
struct DerivedCalories: View {
    var protein: Double?
    var carbs: Double?
    var fat: Double?

    var body: some View {
        let p = (protein ?? 0) * 4, c = (carbs ?? 0) * 4, f = (fat ?? 0) * 9
        let total = Macros.kcal(protein: protein ?? 0, carbs: carbs ?? 0, fat: fat ?? 0)
        VStack(alignment: .leading, spacing: 6) {
            FieldLabel(text: "Calories")
            VStack(alignment: .leading, spacing: 8) {
                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    Text(total.kcalText)
                        .font(.system(.largeTitle, design: .monospaced, weight: .medium))
                        .contentTransition(.numericText(value: total))
                    Text("kcal")
                        .font(.caption.monospaced())
                        .foregroundStyle(.secondary)
                    Spacer(minLength: 8)
                    Text("From macros")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(Theme.accent)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(Theme.accent.opacity(0.16), in: .capsule)
                }
                Text("\(p.kcalText) protein + \(c.kcalText) carbs + \(f.kcalText) fat")
                    .font(.caption2.monospaced())
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(.quaternary.opacity(0.5), in: .rect(cornerRadius: 18))
            .overlay {
                RoundedRectangle(cornerRadius: 18)
                    .strokeBorder(.secondary.opacity(0.4), style: StrokeStyle(lineWidth: 1, dash: [4, 3]))
            }
            .animation(.snappy(duration: 0.2), value: total)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Calories")
        .accessibilityValue("\(total.kcalText) kcal, worked out from protein, carbs and fat")
    }
}

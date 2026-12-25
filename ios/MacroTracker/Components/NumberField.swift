import SwiftUI

/// A decimal-pad field bound to an optional number. Unlike `TextField(value:format:)`, the value
/// updates on every keystroke, so Save enables without leaving the field first. Empty is nil.
struct NumberField: View {
    @Binding var value: Double?
    var prompt = "0"
    @State private var text = ""

    var body: some View {
        TextField(prompt, text: $text)
            .keyboardType(.decimalPad)
            .onChange(of: text) { _, new in
                let parsed = Self.parse(new)
                if parsed != value { value = parsed }
            }
            .onChange(of: value, initial: true) { _, new in
                if new != Self.parse(text) { text = new.map { $0.formatted(.number.grouping(.never)) } ?? "" }
            }
    }

    private static func parse(_ s: String) -> Double? {
        s.isEmpty ? nil : try? Double(s, format: .number)
    }
}

/// One figure to enter in an `InputBox`: a mono number and its unit on one baseline.
struct NumberTile: View {
    var label: String
    @Binding var value: Double?
    var unit: String
    var font: Font = .system(.title2, design: .monospaced, weight: .medium)
    var inset: CGFloat = 16
    @FocusState private var focused: Bool

    var body: some View {
        InputBox(label: label, focused: focused, corner: Theme.tileCorner, inset: inset, minHeight: 58, onTap: { focused = true }) {
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                NumberField(value: $value)
                    .font(font)
                    .focused($focused)
                    .accessibilityLabel(label)
                Text(unit)
                    .font(.caption.monospaced())
                    .foregroundStyle(.secondary)
                    .fixedSize()
            }
        }
    }
}

/// Calories in one large tile with protein, carbs and fat in a row under it. The three stack at
/// accessibility text sizes. Without a `kcal` binding, calories are worked out from the macros and
/// shown read-only (`DerivedCalories`), as on Daily Targets.
struct MacroInputs: View {
    var kcal: Binding<Double?>?
    @Binding var protein: Double?
    @Binding var carbs: Double?
    @Binding var fat: Double?
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    init(kcal: Binding<Double?>? = nil, protein: Binding<Double?>, carbs: Binding<Double?>, fat: Binding<Double?>) {
        self.kcal = kcal
        _protein = protein
        _carbs = carbs
        _fat = fat
    }

    var body: some View {
        VStack(spacing: 12) {
            if let kcal {
                NumberTile(label: "Calories", value: kcal, unit: "kcal",
                           font: .system(.largeTitle, design: .monospaced, weight: .medium), inset: 18)
            } else {
                DerivedCalories(protein: protein, carbs: carbs, fat: fat)
            }
            let layout = dynamicTypeSize.isAccessibilitySize
                ? AnyLayout(VStackLayout(spacing: 12)) : AnyLayout(HStackLayout(alignment: .top, spacing: 10))
            layout {
                small("Protein", $protein)
                small("Carbs", $carbs)
                small("Fat", $fat)
            }
        }
    }

    private func small(_ label: String, _ value: Binding<Double?>) -> some View {
        NumberTile(label: label, value: value, unit: "g",
                   font: .system(.title3, design: .monospaced, weight: .medium), inset: 12)
    }
}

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

/// One figure to enter: label, a large mono number and its unit on one baseline.
struct NumberTile: View {
    var label: String
    @Binding var value: Double?
    var unit: String
    @FocusState private var focused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(label)
                .font(.footnote)
                .foregroundStyle(focused ? Theme.accent : .secondary)
                .accessibilityHidden(true)
            HStack(alignment: .firstTextBaseline, spacing: 5) {
                NumberField(value: $value)
                    .font(.system(.title2, design: .monospaced, weight: .medium))
                    .focused($focused)
                    .accessibilityLabel(label)
                Text(unit)
                    .font(.caption.monospaced())
                    .foregroundStyle(.secondary)
                    .fixedSize()
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(Rectangle())
        .onTapGesture { focused = true }
    }
}

/// Calories and protein over carbs and fat, as a 2×2 grid of `NumberTile`s with hairlines,
/// matching the Today panel. Stacks into one column at accessibility text sizes.
struct MacroInputs: View {
    @Binding var kcal: Double?
    @Binding var protein: Double?
    @Binding var carbs: Double?
    @Binding var fat: Double?
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        let tiles = [
            NumberTile(label: "Calories", value: $kcal, unit: "kcal"),
            NumberTile(label: "Protein", value: $protein, unit: "g"),
            NumberTile(label: "Carbs", value: $carbs, unit: "g"),
            NumberTile(label: "Fat", value: $fat, unit: "g"),
        ]
        if dynamicTypeSize.isAccessibilitySize {
            VStack(spacing: 0) {
                ForEach(tiles.indices, id: \.self) { i in
                    tiles[i]
                    if i < tiles.count - 1 { Divider() }
                }
            }
        } else {
            VStack(spacing: 0) {
                HStack(spacing: 0) { tiles[0]; Divider(); tiles[1] }
                    .fixedSize(horizontal: false, vertical: true)
                Divider()
                HStack(spacing: 0) { tiles[2]; Divider(); tiles[3] }
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

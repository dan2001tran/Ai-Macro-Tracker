import SwiftUI

/// A labeled row for a count that changes in steps, with minus and plus glass buttons around a
/// field that also takes any typed value.
struct QuantityStepper: View {
    var label: String
    @Binding var value: Double?
    var step = 0.5

    var body: some View {
        HStack(spacing: 10) {
            Text(label)
            Spacer()
            Button("Fewer \(label.lowercased())", systemImage: "minus") { value = (value ?? 0) - step }
                .disabled((value ?? 0) <= step)
            NumberField(value: $value, prompt: "1")
                .font(.system(.body, design: .monospaced, weight: .medium))
                .multilineTextAlignment(.center)
                .frame(width: 56)
                .accessibilityLabel(label)
            Button("More \(label.lowercased())", systemImage: "plus") { value = (value ?? 0) + step }
        }
        .labelStyle(.iconOnly)
        .buttonStyle(.glass)
        .buttonBorderShape(.circle)
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
    }
}

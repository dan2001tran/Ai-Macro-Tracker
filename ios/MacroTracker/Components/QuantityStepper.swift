import SwiftUI

/// A label with minus and plus glass buttons around a glass box that also takes any typed count.
struct QuantityStepper: View {
    var label: String
    @Binding var value: Double?
    var step = 0.5
    @FocusState private var focused: Bool

    var body: some View {
        HStack(spacing: 10) {
            Text(label).fontWeight(.medium)
            Spacer()
            Button("Fewer \(label.lowercased())", systemImage: "minus") { value = (value ?? 0) - step }
                .disabled((value ?? 0) <= step)
            InputBox(focused: focused, inset: 8, pencil: false, onTap: { focused = true }) {
                NumberField(value: $value, prompt: "1")
                    .font(.system(.body, design: .monospaced, weight: .medium))
                    .multilineTextAlignment(.center)
                    .focused($focused)
                    .accessibilityLabel(label)
            }
            .frame(width: 76)
            Button("More \(label.lowercased())", systemImage: "plus") { value = (value ?? 0) + step }
        }
        .labelStyle(.iconOnly)
        .buttonStyle(.glass)
        .buttonBorderShape(.circle)
        .controlSize(.large)
        .padding(.horizontal, 4)
    }
}

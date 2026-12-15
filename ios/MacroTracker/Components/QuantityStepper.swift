import SwiftUI

/// A label with minus and plus glass buttons around a glass box that also takes any typed count.
/// The label moves above the buttons at accessibility text sizes.
struct QuantityStepper: View {
    var label: String
    @Binding var value: Double?
    var step = 0.5
    @FocusState private var focused: Bool
    @ScaledMetric(relativeTo: .body) private var boxWidth: CGFloat = 76
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 10)) : AnyLayout(HStackLayout(spacing: 10))
        layout {
            Text(label)
                .fontWeight(.medium)
                .frame(maxWidth: .infinity, alignment: .leading)
            HStack(spacing: 10) {
                Button("Fewer \(label.lowercased())", systemImage: "minus") { value = (value ?? 0) - step }
                    .disabled((value ?? 0) <= step)
                InputBox(focused: focused, inset: 8, pencil: false, onTap: { focused = true }) {
                    NumberField(value: $value, prompt: "1")
                        .font(.system(.body, design: .monospaced, weight: .medium))
                        .multilineTextAlignment(.center)
                        .focused($focused)
                        .accessibilityLabel(label)
                }
                // At accessibility sizes the row has its own line, so the box takes the room the
                // buttons leave instead of a scaled width that would push them off screen.
                .frame(width: dynamicTypeSize.isAccessibilitySize ? nil : boxWidth)
                .frame(maxWidth: dynamicTypeSize.isAccessibilitySize ? .infinity : nil)
                Button("More \(label.lowercased())", systemImage: "plus") { value = (value ?? 0) + step }
            }
            .labelStyle(.iconOnly)
            .buttonStyle(.glass)
            .buttonBorderShape(.circle)
            .controlSize(.large)
        }
        .padding(.horizontal, 4)
    }
}

import SwiftUI

/// A glass row of a few labelled choices, one picked, such as an entry's meal. The chosen one is
/// raised in the accent, as in `IconToggle`. At accessibility text sizes the choices stack.
struct GlassSegments<Option: Hashable & Identifiable>: View {
    var options: [Option]
    @Binding var selection: Option
    var title: (Option) -> String
    @ScaledMetric(relativeTo: .subheadline) private var height: CGFloat = 40
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let stacked = typeSize.isAccessibilitySize
        let layout = stacked ? AnyLayout(VStackLayout(spacing: 2)) : AnyLayout(HStackLayout(spacing: 2))
        layout {
            ForEach(options) { option in
                let isOn = selection == option
                Button { selection = option } label: {
                    Text(title(option))
                        .font(.subheadline.weight(.medium))
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                        .foregroundStyle(isOn ? Color.white : Theme.accent)
                        .frame(maxWidth: .infinity, minHeight: height)
                        .background { if isOn { Capsule().gem() } }
                        // In a row, the glass above and below takes taps too, for a 44 point target.
                        .padding(.vertical, stacked ? 0 : 4)
                        .frame(minHeight: 44)
                        .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(isOn ? .isSelected : [])
            }
        }
        .padding(.horizontal, 4)
        .padding(.vertical, stacked ? 4 : 0)
        .liquidGlass(in: stacked ? AnyShape(.rect(cornerRadius: Theme.corner)) : AnyShape(.capsule), interactive: true)
        .animation(.snappy(duration: 0.2), value: selection)
    }
}

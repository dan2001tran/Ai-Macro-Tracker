import SwiftUI

/// The shared body of `GlassSegments` and `IconToggle`: a glass row of buttons, one picked. A single
/// raised accent capsule sits behind the picked one and slides to the next one tapped. At accessibility
/// text sizes the choices stack and it slides up and down.
struct GlassChoices<Option: Hashable & Identifiable, Label: View>: View {
    var options: [Option]
    @Binding var selection: Option
    /// What a choice shows, sized as the capsule behind it should be.
    @ViewBuilder var label: (Option) -> Label
    @State private var tapped: Option?
    @Namespace private var capsule
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let stacked = typeSize.isAccessibilitySize
        let layout = stacked ? AnyLayout(VStackLayout(spacing: 2)) : AnyLayout(HStackLayout(spacing: 2))
        // Only a tap slides: a form filling itself in as it opens sets the choice without movement.
        let slides = tapped == selection && !reduceMotion
        layout {
            ForEach(options) { option in
                Button {
                    tapped = option
                    selection = option
                } label: {
                    label(option)
                        .foregroundStyle(Theme.accent)
                        .matchedGeometryEffect(id: option, in: capsule)
                        // In a row, the glass above and below takes taps too, for a 44 point target.
                        .padding(.vertical, stacked ? 0 : 4)
                        .frame(minWidth: 44, minHeight: 44)
                        .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(selection == option ? .isSelected : [])
            }
        }
        .overlay {
            ZStack {
                Capsule().gem().matchedGeometryEffect(id: selection, in: capsule, isSource: false)
                // White copies show only inside the capsule, so letters turn white as its edge crosses them.
                ZStack {
                    ForEach(options) { option in
                        label(option).matchedGeometryEffect(id: option, in: capsule, isSource: false)
                    }
                }
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .mask { Capsule().matchedGeometryEffect(id: selection, in: capsule, isSource: false) }
            }
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
        .padding(.horizontal, 4)
        .padding(.vertical, stacked ? 4 : 0)
        .liquidGlass(in: stacked ? AnyShape(.rect(cornerRadius: Theme.corner)) : AnyShape(.capsule), interactive: true)
        .animation(slides ? .snappy(duration: 0.25) : nil, value: selection)
    }
}

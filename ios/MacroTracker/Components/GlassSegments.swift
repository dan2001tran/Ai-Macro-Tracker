import SwiftUI

/// A glass row of a few labelled choices, one picked, such as an entry's meal. The raised accent slides
/// to the chosen one, as in `IconToggle`. At accessibility text sizes the choices stack.
struct GlassSegments<Option: Hashable & Identifiable>: View {
    var options: [Option]
    @Binding var selection: Option
    var title: (Option) -> String
    @ScaledMetric(relativeTo: .subheadline) private var height: CGFloat = 40

    var body: some View {
        GlassChoices(options: options, selection: $selection) { option in
            Text(title(option))
                .font(.subheadline.weight(.medium))
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .frame(maxWidth: .infinity, minHeight: height)
        }
    }
}

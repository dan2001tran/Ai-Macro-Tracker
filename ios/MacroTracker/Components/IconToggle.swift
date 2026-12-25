import SwiftUI

/// What `IconToggle` needs from each choice: a name for VoiceOver and an SF Symbol to show.
protocol IconToggleOption: Hashable, CaseIterable, Identifiable where AllCases: RandomAccessCollection {
    var title: String { get }
    var systemImage: String { get }
}

/// A compact glass switch drawn as icons, for flipping one screen between views of the same data
/// (History's list and calendar). The raised accent slides to the chosen side. Made to sit in a toolbar
/// with its shared background hidden, since it brings its own glass.
struct IconToggle<Option: IconToggleOption>: View {
    @Binding var selection: Option
    @ScaledMetric(relativeTo: .body) private var width: CGFloat = 46
    @ScaledMetric(relativeTo: .body) private var height: CGFloat = 36

    var body: some View {
        GlassChoices(options: Array(Option.allCases), selection: $selection) { option in
            Image(systemName: option.systemImage)
                .font(.body.weight(.semibold))
                .frame(width: width, height: height)
                .accessibilityLabel(option.title)
        }
        // It sits in the toolbar, so it grows with text only up to the largest standard size.
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
    }
}

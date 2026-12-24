import SwiftUI

/// What `IconToggle` needs from each choice: a name for VoiceOver and an SF Symbol to show.
protocol IconToggleOption: Hashable, CaseIterable, Identifiable where AllCases: RandomAccessCollection {
    var title: String { get }
    var systemImage: String { get }
}

/// A compact glass switch drawn as icons, for flipping one screen between views of the same data
/// (History's list and calendar). The chosen side is raised in the accent. Made to sit in a toolbar
/// with its shared background hidden, since it brings its own glass.
struct IconToggle<Option: IconToggleOption>: View {
    @Binding var selection: Option
    @ScaledMetric(relativeTo: .body) private var width: CGFloat = 46
    @ScaledMetric(relativeTo: .body) private var height: CGFloat = 36

    var body: some View {
        HStack(spacing: 2) {
            ForEach(Option.allCases) { option in
                let isOn = selection == option
                Button { selection = option } label: {
                    Image(systemName: option.systemImage)
                        .font(.body.weight(.semibold))
                        .foregroundStyle(isOn ? Color.white : Theme.accent)
                        .frame(width: width, height: height)
                        .background { if isOn { Capsule().gem() } }
                        // The glass around the capsule takes taps too, which makes each side 44 points tall.
                        .padding(.vertical, 4)
                        .frame(minWidth: 44, minHeight: 44)
                        .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(option.title)
                .accessibilityAddTraits(isOn ? .isSelected : [])
            }
        }
        .padding(.horizontal, 4)
        .liquidGlass(in: .capsule, interactive: true)
        .animation(.snappy(duration: 0.2), value: selection)
        // It sits in the toolbar, so it grows with text only up to the largest standard size.
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
    }
}

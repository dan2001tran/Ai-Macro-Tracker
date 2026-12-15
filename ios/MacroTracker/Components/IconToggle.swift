import SwiftUI

/// What `IconToggle` needs from each choice: a name for VoiceOver and an SF Symbol to show.
protocol IconToggleOption: Hashable, CaseIterable, Identifiable where AllCases: RandomAccessCollection {
    var title: String { get }
    var systemImage: String { get }
}

/// A compact segmented switch drawn as icons, for flipping one screen between views of the same data
/// (History's list and calendar). Made to sit in a toolbar.
struct IconToggle<Option: IconToggleOption>: View {
    @Binding var selection: Option

    var body: some View {
        Picker("View", selection: $selection) {
            ForEach(Option.allCases) { option in
                Image(systemName: option.systemImage)
                    .accessibilityLabel(option.title)
                    .tag(option)
            }
        }
        .pickerStyle(.segmented)
        .fixedSize()
    }
}

import SwiftUI

/// A labeled text field row: a small caption over the field, the caption turning accent while
/// editing. Tapping anywhere on the row starts editing.
struct TextInputRow: View {
    var label: String
    @Binding var text: String
    var prompt = ""
    var font: Font = .body
    var axis: Axis = .horizontal
    @FocusState private var focused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label)
                .font(.caption)
                .foregroundStyle(focused ? Theme.accent : .secondary)
                .accessibilityHidden(true)
            TextField(prompt, text: $text, axis: axis)
                .font(font)
                .focused($focused)
                .accessibilityLabel(label)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(Rectangle())
        .onTapGesture { focused = true }
    }
}

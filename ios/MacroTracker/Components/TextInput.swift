import SwiftUI

/// A labeled text field in an `InputBox`. Tapping anywhere on the box starts editing.
struct TextInput: View {
    var label: String
    @Binding var text: String
    var prompt = ""
    var font: Font = .body
    var axis: Axis = .horizontal
    @FocusState private var focused: Bool

    var body: some View {
        InputBox(label: label, focused: focused, onTap: { focused = true }) {
            TextField(prompt, text: $text, axis: axis)
                .font(font)
                .focused($focused)
                .accessibilityLabel(label)
        }
    }
}

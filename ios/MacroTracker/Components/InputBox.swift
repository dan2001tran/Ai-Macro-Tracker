import SwiftUI

/// The liquid glass box every input sits in: a label above, a pencil at the trailing edge and an
/// accent edge while editing, so a field reads as something to tap rather than a value on display.
struct InputBox<Field: View>: View {
    var label: String?
    var focused: Bool
    var corner: CGFloat = 16
    var inset: CGFloat = 16
    var minHeight: CGFloat = 50
    var pencil = true
    var onTap: () -> Void
    @ViewBuilder var field: Field

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            if let label { FieldLabel(text: label, focused: focused) }
            HStack(spacing: 8) {
                field
                if pencil {
                    Image(systemName: "pencil")
                        .font(.footnote.weight(.medium))
                        .foregroundStyle(focused ? Theme.accent : .secondary)
                        .accessibilityHidden(true)
                }
            }
            .padding(.horizontal, inset)
            .padding(.vertical, 12)
            .frame(maxWidth: .infinity, minHeight: minHeight, alignment: .leading)
            .contentShape(.rect(cornerRadius: corner))
            .liquidGlass(in: .rect(cornerRadius: corner), interactive: true)
            .overlay {
                RoundedRectangle(cornerRadius: corner)
                    .strokeBorder(Theme.accent, lineWidth: 1.5)
                    .opacity(focused ? 1 : 0)
            }
            .onTapGesture(perform: onTap)
        }
        .animation(.snappy(duration: 0.2), value: focused)
    }
}

/// The small label above an input or figure box, accent while its box is being edited.
struct FieldLabel: View {
    var text: String
    var focused = false

    var body: some View {
        Text(text)
            .font(.footnote.weight(.medium))
            .foregroundStyle(focused ? Theme.accent : .secondary)
            .padding(.horizontal, 4)
            .accessibilityHidden(true)
    }
}

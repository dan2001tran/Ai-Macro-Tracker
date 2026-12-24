import SwiftUI

/// A round button in the app's own liquid glass with one accent symbol, such as Foods' plus. Use it
/// for icon-only actions inside or beside glass cards, so they match the cards and form buttons.
struct GlassIconButton: View {
    var title: String
    var systemImage: String
    var action: () -> Void
    @ScaledMetric(relativeTo: .body) private var size: CGFloat = 44
    @Environment(\.isEnabled) private var isEnabled

    init(_ title: String, systemImage: String, action: @escaping () -> Void) {
        self.title = title
        self.systemImage = systemImage
        self.action = action
    }

    var body: some View {
        // Grows with text, but stops before it crowds the row it sits in, and never drops below 44.
        let side = min(max(size, 44), 64)
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.body.weight(.semibold))
                .foregroundStyle(Theme.accent)
                .frame(width: side, height: side)
                .contentShape(.circle)
        }
        .buttonStyle(.plain)
        .liquidGlass(in: .circle, interactive: true)
        .opacity(isEnabled ? 1 : 0.4)
        .accessibilityLabel(title)
    }
}

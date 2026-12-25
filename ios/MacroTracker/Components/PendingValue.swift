import SwiftUI

/// How a day's values are drawn: as they are, not at all, or as placeholder bars once a load is slow.
enum DayValues {
    case loaded, blank, bars
}

extension EnvironmentValues {
    /// Set by `DayContent` for everything inside it.
    @Entry var dayValues = DayValues.loaded
}

extension View {
    /// For anything that belongs to one day: keeps its room but hides it while that day loads, then fades it in.
    /// Set `bar` to false for what makes no sense as a placeholder bar, such as a coloured pill.
    func pendingValue(bar: Bool = true) -> some View { modifier(PendingValue(bar: bar)) }
}

private struct PendingValue: ViewModifier {
    var bar: Bool
    @Environment(\.dayValues) private var values
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        let opacity = values == .loaded ? 1 : values == .bars && bar ? 0.5 : 0
        content
            .redacted(reason: values == .loaded ? [] : .placeholder)
            // Hiding is instant, so the last day's figures never linger under the new date.
            .animation(values == .blank || reduceMotion ? nil : .easeOut(duration: 0.15)) { $0.opacity(opacity) }
    }
}

import SwiftUI

extension View {
    /// The side margins of a scrolling screen: 20 points, except beside a vertical system bar (a closed or
    /// open iPhone Duo), where the safe area already leaves that room. Use it instead of padding by hand.
    func screenMargin() -> some View { modifier(ScreenMargin()) }
}

private struct ScreenMargin: ViewModifier {
    func body(content: Content) -> some View {
        if #available(iOS 27.1, *) {
            content.modifier(BarAwareMargin())
        } else {
            content.padding(.horizontal, 20)
        }
    }
}

@available(iOS 27.1, *)
private struct BarAwareMargin: ViewModifier {
    @Environment(\.toolbarVerticalEdge) private var barEdge

    func body(content: Content) -> some View {
        content
            .padding(.leading, barEdge == .leading ? 0 : 20)
            .padding(.trailing, barEdge == .trailing ? 0 : 20)
    }
}

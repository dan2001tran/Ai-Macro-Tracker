import SwiftUI

extension View {
    /// The side margins of a scrolling screen: 20 points, except beside a vertical system bar (a closed or
    /// open iPhone Duo), where the safe area already leaves that room. Use it instead of padding by hand.
    func screenMargin(_ edges: Edge.Set = .horizontal) -> some View { modifier(ScreenMargin(edges: edges)) }
}

private struct ScreenMargin: ViewModifier {
    var edges: Edge.Set

    func body(content: Content) -> some View {
        if #available(iOS 27.1, *) {
            content.modifier(BarAwareMargin(edges: edges))
        } else {
            content.padding(edges, 20)
        }
    }
}

@available(iOS 27.1, *)
private struct BarAwareMargin: ViewModifier {
    var edges: Edge.Set
    @Environment(\.toolbarVerticalEdge) private var barEdge

    func body(content: Content) -> some View {
        content
            .padding(.leading, edges.contains(.leading) && barEdge != .leading ? 20 : 0)
            .padding(.trailing, edges.contains(.trailing) && barEdge != .trailing ? 20 : 0)
    }
}

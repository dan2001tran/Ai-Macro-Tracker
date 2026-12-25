import SwiftUI

/// Places a day's summary and its log: two panes on an open iPhone Duo, one scrolling column everywhere
/// else. Keep sheets, alerts and data outside it, because closing the Duo rebuilds what is inside.
/// To use it inside another pane, give it a compact `horizontalSizeClass` and it stays one column.
struct DayPanes<Summary: View, Log: View>: View {
    @ViewBuilder var summary: Summary
    @ViewBuilder var log: Log
    @Environment(\.horizontalSizeClass) private var width
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        if #available(iOS 27.1, *), width == .regular {
            GeometryReader { geo in
                // From this size up, the title leaves an upright Duo's content area wider than tall, and
                // the arrangement then drops the log instead of stacking it. Folded, divide it at the fold by hand.
                if geo.isWide || dynamicTypeSize < .accessibility3 {
                    panes(in: geo)
                } else if let fold = geo.activeFold {
                    VStack(spacing: fold.height) {
                        Pane(outerEdge: .leading, clips: true) { summary }.frame(height: fold.minY)
                            .environment(\.hidesCutLines, true)
                        Pane(outerEdge: .trailing, clips: true) { log }
                    }
                } else {
                    column
                }
            }
        } else {
            column
        }
    }

    private var column: some View {
        ScrollView {
            VStack(spacing: 12) {
                summary
                log
            }
            .screenMargin()
            .padding(.bottom, 20)
        }
    }

    @available(iOS 27.1, *)
    private func panes(in geo: GeometryProxy) -> some View {
        // Flat, the summary takes only its own height, up to half, so the log follows it directly.
        // Folded, that would cut the log off at the fold, so the fold divides them.
        let folded = geo.activeFold != nil
        return ArrangementView {
            Pane(outerEdge: .leading, clips: folded || dynamicTypeSize.isAccessibilitySize) { summary }
                .splitArrangementFixedLayoutSize(horizontal: false, vertical: !folded)
                .splitArrangementLayoutSize(maxHeight: folded ? nil : geo.size.height / 2)
        } secondary: {
            Pane(outerEdge: .trailing, clips: true) { log }
        }
        .arrangementViewStyle(.split)
        // Side by side, a title that left with the scrolling log would pull the summary up with it.
        .toolbarMinimizationBehavior(geo.isWide ? .never : .automatic, for: .navigationBar)
    }
}

/// One side of the split, scrolling on its own.
@available(iOS 27.1, *)
private struct Pane<Content: View>: View {
    /// The side away from the other pane when they sit side by side.
    var outerEdge: Edge.Set
    /// Whether content must stop at the pane's edge when one pane is above the other.
    var clips: Bool
    @ViewBuilder var content: Content
    @Environment(\.splitArrangementAxis) private var axis

    var body: some View {
        let sideBySide = axis == .horizontal
        ScrollView {
            VStack(spacing: 12) { content }
                .screenMargin(sideBySide ? outerEdge : .horizontal)
                // Narrower beside the other pane, so names keep their room.
                .padding(sideBySide ? (outerEdge == .leading ? .trailing : .leading) : [], 8)
                .padding(.bottom, outerEdge == .leading ? 12 : 20)
        }
        // A pane's edge would otherwise cut the cards' shadows in a straight line.
        .scrollClipDisabled(sideBySide || !clips)
    }
}

extension EnvironmentValues {
    /// Whether the pane is short enough to end in the middle of the summary, so `wholeLine()` applies.
    @Entry var hidesCutLines = false
}

extension View {
    /// For one line of the summary: above the fold of an iPhone Duo at the largest text sizes, it shows only
    /// once all of it fits, so the pane's bottom edge never cuts through letters. Changes nothing elsewhere.
    func wholeLine() -> some View { modifier(WholeLine()) }
}

private struct WholeLine: ViewModifier {
    @Environment(\.hidesCutLines) private var hidesCutLines

    func body(content: Content) -> some View {
        if hidesCutLines {
            content.scrollTransition(.animated.threshold(.visible(1)), axis: .vertical) { line, phase in
                line.opacity(phase == .bottomTrailing ? 0 : 1)
            }
        } else {
            content
        }
    }
}

extension View {
    /// Keeps a loading or error message off the fold of a partly folded iPhone Duo, in the half before it.
    /// Changes nothing on any other display.
    @ViewBuilder func clearOfFold() -> some View {
        if #available(iOS 27.1, *) {
            modifier(ClearOfFold())
        } else {
            self
        }
    }
}

@available(iOS 27.1, *)
private struct ClearOfFold: ViewModifier {
    @State private var folded = false

    func body(content: Content) -> some View {
        Group {
            // Only when folded, because a GeometryReader fills the screen and the background behind it grows too.
            if folded {
                GeometryReader { geo in
                    let fold = geo.activeFold
                    let upright = fold.map { $0.width > $0.height } ?? false
                    content
                        .frame(maxWidth: upright ? .infinity : fold?.minX ?? .infinity,
                               maxHeight: upright ? fold?.minY : .infinity)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                }
            } else {
                content
            }
        }
        .onHingeChange { _, new in folded = new.hinge?.status == .partiallyOpen }
    }
}

@available(iOS 27.1, *)
private extension GeometryProxy {
    /// Whether the display is wider than tall, bars included.
    var isWide: Bool {
        size.width + safeAreaInsets.leading + safeAreaInsets.trailing > size.height + safeAreaInsets.top + safeAreaInsets.bottom
    }

    /// The fold of a partly folded iPhone Duo. None when it is flat or closed.
    var activeFold: CGRect? { reservedRegions(kind: .division).first(where: \.isActive)?.frame }
}

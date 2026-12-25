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
                // Flat, the summary takes only its own height, so the log follows it directly. Folded, that
                // would cut the log off at the fold, and at accessibility sizes it would leave the log a
                // sliver, so there the panes share the height.
                let hugs = geo.activeFold == nil && !dynamicTypeSize.isAccessibilitySize
                ArrangementView {
                    Pane(outerEdge: .leading, clips: !hugs) { summary }
                        .splitArrangementFixedLayoutSize(horizontal: false, vertical: hugs)
                } secondary: {
                    Pane(outerEdge: .trailing, clips: true) { log }
                }
                .arrangementViewStyle(.split)
            }
        } else {
            ScrollView {
                VStack(spacing: 12) {
                    summary
                    log
                }
                .screenMargin()
                .padding(.bottom, 20)
            }
        }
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

extension View {
    /// Keeps a loading or error message off the fold of a partly folded iPhone Duo, in the half before it.
    @ViewBuilder func clearOfFold() -> some View {
        if #available(iOS 27.1, *) {
            GeometryReader { geo in
                let fold = geo.activeFold
                let upright = fold.map { $0.width > $0.height } ?? false
                frame(maxWidth: upright ? .infinity : fold?.minX ?? .infinity,
                      maxHeight: upright ? fold?.minY : .infinity)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            }
        } else {
            self
        }
    }
}

@available(iOS 27.1, *)
private extension GeometryProxy {
    /// The fold of a partly folded iPhone Duo. None when it is flat or closed.
    var activeFold: CGRect? { reservedRegions(kind: .division).first(where: \.isActive)?.frame }
}

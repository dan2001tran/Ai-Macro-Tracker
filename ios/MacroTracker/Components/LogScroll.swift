import SwiftUI

/// Where a scrolled log was left: its first row in full view under the title, and how far under the title it starts.
struct LogPlace: Equatable {
    var row: Int
    var offset: CGFloat

    init(row: Int, offset: CGFloat) {
        self.row = row
        self.offset = offset
    }

    /// Nil at rest, where a new layout should start at its own top. `rows` are tops in the content, and `top`
    /// is the part of the content just under the bars, title included.
    init?(rows: [Int: CGFloat], top: CGFloat) {
        guard top > 0.5, let first = rows.filter({ $0.value >= top }).min(by: { $0.value < $1.value })
            ?? rows.max(by: { $0.value < $1.value }) else { return nil }
        self.init(row: first.key, offset: first.value - top)
    }

    /// The top that puts the row back, as near as the content's length allows. Nil without that row.
    func top(rows: [Int: CGFloat], maxTop: CGFloat) -> CGFloat? {
        rows[row].map { min(max($0 - offset, 0), max(maxTop, 0)) }
    }
}

/// The scroll view under a day's log. One built for another iPhone Duo pose starts at `place`, which only the
/// user's own scrolling moves, so a pose too long or short to match it doesn't lose it. Mark rows with `logRow(_:)`.
struct LogScroll<Content: View>: View {
    @Binding var place: LogPlace?
    @ViewBuilder var content: Content
    @State private var position = ScrollPosition()
    @State private var live = Live()

    /// Not observed, because it changes on every frame of a scroll.
    private final class Live {
        var rows: [Int: CGFloat] = [:]
        var geometry: ScrollGeometry?
        /// Until the user scrolls, because the bars and the rows settle over several layouts.
        var restoring = true
        /// The top inset with the title showing, taken before the first touch. Scrolling a closed Duo takes the
        /// title away and shrinks the inset, but the next layout starts with the title back.
        var titleInset: CGFloat = 0
        var touched = false

        var top: CGFloat? { geometry.map { $0.contentOffset.y + $0.contentInsets.top } }
    }

    var body: some View {
        ScrollView { content.coordinateSpace(.named(LogRowTops.space)) }
            .scrollPosition($position)
            .onScrollGeometryChange(for: ScrollGeometry.self, of: { $0 }) { _, new in
                live.geometry = new
                if !live.touched { live.titleInset = new.contentInsets.top }
                restore()
            }
            .onPreferenceChange(LogRowTops.self) { rows in
                live.rows = rows
                // Another day's rows: leave the scroll alone and note where it is.
                if !rows.isEmpty, place.map({ rows[$0.row] == nil }) ?? true {
                    live.restoring = false
                    record()
                }
                restore()
            }
            .onScrollPhaseChange { _, phase, context in
                live.geometry = context.geometry
                if phase != .idle { live.touched = true }
                if phase == .interacting || phase == .animating { live.restoring = false }
                if phase == .idle, !live.restoring { record() }
            }
    }

    private func record() {
        guard !live.rows.isEmpty, let geometry = live.geometry else { return }
        let new = LogPlace(rows: live.rows, top: geometry.contentOffset.y + live.titleInset)
        if new != place { place = new }
    }

    private func restore() {
        guard live.restoring, let geometry = live.geometry, let top = live.top,
              let wanted = place?.top(rows: live.rows, maxTop: geometry.contentSize.height - geometry.containerSize.height),
              abs(wanted - top) > 0.5 else { return }
        // Opening or closing the Duo is animated, and an animated scroll would look like the user's.
        withTransaction(\.disablesAnimations, true) { position.scrollTo(y: wanted) }
    }
}

/// The top of each marked row, in the content of its `LogScroll`.
private struct LogRowTops: PreferenceKey {
    static let space = "LogScroll"
    static let defaultValue: [Int: CGFloat] = [:]

    static func reduce(value: inout [Int: CGFloat], nextValue: () -> [Int: CGFloat]) {
        value.merge(nextValue()) { $1 }
    }
}

extension View {
    /// Marks a row that `LogScroll` can keep in place.
    func logRow(_ id: Int) -> some View {
        background {
            GeometryReader { geo in
                Color.clear.preference(key: LogRowTops.self, value: [id: geo.frame(in: .named(LogRowTops.space)).minY])
            }
        }
    }
}

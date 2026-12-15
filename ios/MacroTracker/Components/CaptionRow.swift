import SwiftUI

/// A caption line ("Logged … 1,433 kcal"): a title on the left and an optional figure on the right.
/// Pass it as the first row of a `FormSection`, or set `loose` to put it over separate glass cards.
struct CaptionRow<Trailing: View>: View {
    var title: String
    var loose = false
    var trailing: Trailing

    init(_ title: String, loose: Bool = false, @ViewBuilder trailing: () -> Trailing) {
        self.title = title
        self.loose = loose
        self.trailing = trailing()
    }

    var body: some View {
        HStack {
            Text(title)
            Spacer()
            trailing.monospaced()
        }
        .font(loose ? .footnote : .caption)
        .foregroundStyle(.secondary)
        .padding(.horizontal, loose ? 4 : 16)
        .padding(.vertical, loose ? 0 : 11)
    }
}

extension CaptionRow where Trailing == EmptyView {
    init(_ title: String, loose: Bool = false) {
        self.init(title, loose: loose) { EmptyView() }
    }
}

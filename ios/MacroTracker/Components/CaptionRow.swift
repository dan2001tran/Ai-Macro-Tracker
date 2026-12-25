import SwiftUI

/// A caption line ("Logged … 1,433 kcal"): a title on the left and an optional figure on the right,
/// or under the title when both don't fit.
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
        ViewThatFits(in: .horizontal) {
            HStack {
                Text(title)
                Spacer()
                figure
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                figure
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .font(loose ? .footnote : .caption)
        .foregroundStyle(.secondary)
        .padding(.horizontal, loose ? 4 : 16)
        .padding(.vertical, loose ? 0 : 11)
    }

    private var figure: some View { trailing.monospaced().lineLimit(1).minimumScaleFactor(0.6) }
}

extension CaptionRow where Trailing == EmptyView {
    init(_ title: String, loose: Bool = false) {
        self.init(title, loose: loose) { EmptyView() }
    }
}

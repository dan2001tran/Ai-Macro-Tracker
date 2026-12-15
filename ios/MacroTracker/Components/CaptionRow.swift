import SwiftUI

/// The caption line at the top of a glass card ("Logged … 1,433 kcal"): a title on the left and an
/// optional figure on the right. Pass it as the first row of a `FormSection`.
struct CaptionRow<Trailing: View>: View {
    var title: String
    var trailing: Trailing

    init(_ title: String, @ViewBuilder trailing: () -> Trailing) {
        self.title = title
        self.trailing = trailing()
    }

    var body: some View {
        HStack {
            Text(title)
            Spacer()
            trailing.monospaced()
        }
        .font(.caption)
        .foregroundStyle(.secondary)
        .padding(.horizontal, 16)
        .padding(.vertical, 11)
    }
}

extension CaptionRow where Trailing == EmptyView {
    init(_ title: String) {
        self.init(title) { EmptyView() }
    }
}

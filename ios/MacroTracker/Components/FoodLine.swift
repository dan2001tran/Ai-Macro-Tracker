import SwiftUI

/// A food's name and serving with its calories and macro split: the content of Today's entry rows and
/// Foods' rows. The figures sit on the right, or under the name at accessibility text sizes.
struct FoodLine: View {
    var name: String
    var serving: String
    var macros: Macros
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        // At accessibility sizes the name and the numbers can't share a line without breaking
        // words and cutting off the macro split, so the numbers go under the name.
        let stacked = dynamicTypeSize.isAccessibilitySize
        let layout = stacked ? AnyLayout(VStackLayout(alignment: .leading, spacing: 6))
                             : AnyLayout(HStackLayout(alignment: .firstTextBaseline))
        layout {
            VStack(alignment: .leading, spacing: 2) {
                Text(name).font(.subheadline.weight(.medium))
                Text(serving).font(.caption).foregroundStyle(.secondary)
            }
            if !stacked { Spacer() }
            VStack(alignment: stacked ? .leading : .trailing, spacing: 2) {
                Text(macros.kcal.kcalText).font(.subheadline.monospaced())
                MacroSplit(macros)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .minimumScaleFactor(stacked ? 0.6 : 1)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, 11)
    }
}

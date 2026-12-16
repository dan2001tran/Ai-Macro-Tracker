import SwiftUI

/// One logged entry: name and serving on the left, calories and the macro split on the right.
struct EntryRow: View {
    var entry: Entry

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            VStack(alignment: .leading, spacing: 2) {
                Text(entry.name).font(.subheadline.weight(.medium))
                Text(servingText).font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 2) {
                Text(entry.eaten.kcal.kcalText).font(.subheadline.monospaced())
                MacroSplit(entry.eaten)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 11)
        .contentShape(Rectangle())
    }

    private var servingText: String {
        let qty = entry.quantity == 1 ? "" : "\(entry.quantity.macroText) × "
        return qty + (entry.serving.isEmpty ? "1 serving" : entry.serving)
    }
}

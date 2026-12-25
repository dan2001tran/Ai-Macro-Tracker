import SwiftUI

/// One logged entry, with the amounts eaten rather than one serving's.
struct EntryRow: View {
    var entry: Entry

    var body: some View {
        FoodLine(name: entry.name, serving: servingText, macros: entry.eaten)
            .padding(.horizontal, 16)
            .contentShape(Rectangle())
    }

    private var servingText: String {
        let qty = entry.quantity == 1 ? "" : "\(entry.quantity.macroText) × "
        return qty + (entry.serving.isEmpty ? "1 serving" : entry.serving)
    }
}

import SwiftUI

/// Protein, carbs and fat on one monospaced line: "38P 62C 11F". Every list draws the split with this,
/// so changing it here changes it everywhere. The caller picks the font and colour.
struct MacroSplit: View {
    var protein: Double
    var carbs: Double
    var fat: Double

    init(protein: Double, carbs: Double, fat: Double) {
        self.protein = protein
        self.carbs = carbs
        self.fat = fat
    }

    init(_ macros: Macros) {
        self.init(protein: macros.protein_g, carbs: macros.carbs_g, fat: macros.fat_g)
    }

    var body: some View {
        Text("\(protein.macroText)P \(carbs.macroText)C \(fat.macroText)F")
            .monospaced()
            .lineLimit(1)
    }
}

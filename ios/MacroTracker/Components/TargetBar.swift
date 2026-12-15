import SwiftUI

/// A figure against its target, "2,180 / 2,300 kcal", over a thin accent line filled to the share eaten.
struct TargetBar: View {
    var eaten: String
    var target: String
    var fraction: Double

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("\(Text(eaten))\(Text(" / \(target)").foregroundStyle(.secondary))")
                .font(.footnote.monospaced())
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            AccentLine(fraction: fraction)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

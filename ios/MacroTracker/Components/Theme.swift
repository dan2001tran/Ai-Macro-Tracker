import SwiftUI

/// The visual system: one indigo accent, Liquid Glass containers over a soft glow, SF for words and
/// SF Mono for figures. Standing pills on calories and protein are the signature.
enum Theme {
    static let accent = Color.indigo
    static let corner: CGFloat = 22
}

extension View {
    func glassCard() -> some View {
        glassEffect(.regular, in: .rect(cornerRadius: Theme.corner))
    }
}

struct GlowBackground: View {
    var body: some View {
        ZStack {
            Color(.systemGroupedBackground)
            RadialGradient(colors: [Theme.accent.opacity(0.3), .clear],
                           center: UnitPoint(x: 0.25, y: 0.05), startRadius: 0, endRadius: 380)
        }
        .ignoresSafeArea()
    }
}

/// A thin track with the accent filled to `fraction`.
struct AccentLine: View {
    var fraction: Double

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(.quaternary)
                Capsule().fill(Theme.accent)
                    .frame(width: geo.size.width * min(max(fraction, 0), 1))
                    .shadow(color: Theme.accent.opacity(0.6), radius: 5, y: 1)
            }
        }
        .frame(height: 3)
    }
}

/// Where a figure stands against its target.
enum Standing: Equatable {
    case onTrack, behind, over, done

    var label: String {
        switch self {
        case .onTrack: "On track"
        case .behind: "Behind"
        case .over: "Over"
        case .done: "Done"
        }
    }

    var tint: Color {
        switch self {
        case .onTrack, .done: .green
        case .behind: .orange
        case .over: .red
        }
    }

    /// Calories: only going over is bad. Under half a kcal over still displays as 0, so it isn't over.
    static func calories(eaten: Double, target: Double) -> Standing {
        eaten - target >= 0.5 ? .over : .onTrack
    }

    /// Protein: behind when the share eaten lags the share of the eating day gone by more than 15 points.
    static func protein(eaten: Double, target: Double, dayFraction: Double) -> Standing {
        guard target > 0 else { return .onTrack }
        let share = eaten / target
        if share >= 1 { return .done }
        return share + 0.15 < dayFraction ? .behind : .onTrack
    }

    /// How much of the eating day (6:00 to 22:00) has passed: 1 for any past day, 0 before 6:00 today.
    static func dayFraction(for date: String, now: Date = .now, calendar: Calendar = .current) -> Double {
        guard let d = DayKey.date(date), !calendar.isDate(d, inSameDayAs: now) else {
            let hour = Double(calendar.component(.hour, from: now)) + Double(calendar.component(.minute, from: now)) / 60
            return min(max((hour - 6) / 16, 0), 1)
        }
        return d < now ? 1 : 0
    }
}

struct StandingPill: View {
    var standing: Standing
    /// Words in place of the standing's own label, such as "Protein behind" in a list of days.
    var text: String? = nil

    var body: some View {
        HStack(spacing: 4) {
            Circle().frame(width: 5, height: 5)
            Text(text ?? standing.label)
        }
        .font(.caption2.weight(.semibold))
        .foregroundStyle(standing.tint)
        .padding(.horizontal, 7)
        .padding(.vertical, 3)
        .background(standing.tint.opacity(0.14), in: Capsule())
    }
}

import SwiftUI

/// The visual system: one indigo accent, Liquid Glass containers over a soft glow, SF for words and
/// SF Mono for figures. Standing pills on calories and protein are the signature.
enum Theme {
    static let accent = Color.indigo
    static let corner: CGFloat = 22
    /// Figure boxes (`NumberTile`, `DerivedCalories`), a step under the cards.
    static let tileCorner: CGFloat = 18
}

extension View {
    /// The app's one glass surface: Liquid Glass with depth, so it reads as a raised pane rather than a
    /// flat fill. A bright top edge, a faint accent shade along the bottom, and a close and a far
    /// shadow. Every card, input box and glass button uses this, so changing it here changes them all.
    func liquidGlass<S: Shape>(in shape: S, interactive: Bool = false) -> some View {
        modifier(LiquidGlass(shape: shape, interactive: interactive))
    }

    /// A glass card in the standard corner radius.
    func glassCard() -> some View {
        liquidGlass(in: .rect(cornerRadius: Theme.corner))
    }

    /// The accent edge of the one thing being edited or shown: a focused input box, or the chosen day in a list.
    func accentEdge(_ shown: Bool, corner: CGFloat = Theme.corner) -> some View {
        overlay {
            RoundedRectangle(cornerRadius: corner)
                .strokeBorder(Theme.accent, lineWidth: 1.5)
                .opacity(shown ? 1 : 0)
                .allowsHitTesting(false)
        }
    }

    /// The small tinted capsule behind a word or two, such as a standing or "From macros".
    func tintedPill(_ tint: Color, horizontalPadding: CGFloat = 7, tintOpacity: Double = 0.14) -> some View {
        font(.caption2.weight(.semibold))
            .foregroundStyle(tint)
            .padding(.horizontal, horizontalPadding)
            .padding(.vertical, 3)
            .background(tint.opacity(tintOpacity), in: .capsule)
    }
}

private struct LiquidGlass<S: Shape>: ViewModifier {
    var shape: S
    var interactive: Bool
    @Environment(\.colorScheme) private var colorScheme

    func body(content: Content) -> some View {
        // On a dark ground a full-white edge glares, so dark mode uses a softer one.
        let edge = colorScheme == .dark ? 0.35 : 0.8
        content
            .glassEffect(interactive ? .regular.interactive() : .regular, in: shape)
            .overlay {
                shape
                    .fill(LinearGradient(colors: [.clear, Theme.accent.opacity(0.08)],
                                         startPoint: UnitPoint(x: 0.5, y: 0.55), endPoint: .bottom))
                    .allowsHitTesting(false)
            }
            .overlay {
                shape
                    .stroke(LinearGradient(colors: [.white.opacity(edge), .white.opacity(edge / 8)],
                                           startPoint: .top, endPoint: .bottom), lineWidth: 1)
                    .allowsHitTesting(false)
            }
            .shadow(color: .black.opacity(0.06), radius: 3, y: 2)
            .shadow(color: Theme.accent.opacity(0.18), radius: 18, y: 12)
    }
}

extension Shape {
    /// A raised accent fill for whatever is selected or primary (a toggle's chosen side, the chosen
    /// calendar day): lighter at the top, with a highlight edge and an accent shadow.
    func gem() -> some View {
        fill(LinearGradient(colors: [Theme.accent.mix(with: .white, by: 0.22), Theme.accent,
                                     Theme.accent.mix(with: .black, by: 0.15)],
                            startPoint: .top, endPoint: .bottom))
            .overlay {
                self.stroke(LinearGradient(colors: [.white.opacity(0.55), .clear], startPoint: .top, endPoint: .center),
                       lineWidth: 1)
            }
            .shadow(color: Theme.accent.opacity(0.4), radius: 5, y: 3)
    }
}

/// The ground of every screen, with a soft accent glow at the top left. The glow widens with an open iPhone
/// Duo, so its right side isn't flat, and keeps one size on every phone.
struct GlowBackground: View {
    var body: some View {
        GeometryReader { geo in
            ZStack {
                Color(.systemGroupedBackground)
                // Up to 475 points wide, which covers a closed Duo, the glow is 380.
                RadialGradient(colors: [Theme.accent.opacity(0.3), .clear],
                               center: UnitPoint(x: 0.25, y: 0.05), startRadius: 0, endRadius: max(380, geo.size.width * 0.8))
            }
        }
        .ignoresSafeArea()
    }
}

/// A thin sunken track with a raised accent bar filled to `fraction`.
struct AccentLine: View {
    var fraction: Double

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(.quaternary.shadow(.inner(color: .black.opacity(0.18), radius: 1, y: 1)))
                Capsule()
                    .fill(LinearGradient(colors: [Theme.accent.mix(with: .white, by: 0.25), Theme.accent],
                                         startPoint: .top, endPoint: .bottom))
                    .frame(width: geo.size.width * min(max(fraction, 0), 1))
                    .shadow(color: Theme.accent.opacity(0.5), radius: 3, y: 1)
            }
        }
        .frame(height: 4)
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

/// A standing as a dot: in its pill, under a calendar day and in the calendar's key. Without a standing it
/// is clear but keeps its room.
struct StandingDot: View {
    var standing: Standing?
    /// The calendar key draws its dots a point larger than the pill and the calendar days do.
    var size: CGFloat = 5

    var body: some View {
        Circle().fill(standing?.tint ?? .clear).frame(width: size, height: size)
    }
}

/// A standing as a small tinted capsule, always on one line. Give it its own line where it doesn't fit.
struct StandingPill: View {
    var standing: Standing
    /// Words in place of the standing's own label, such as "Protein behind" in a list of days.
    var text: String? = nil

    var body: some View {
        HStack(spacing: 4) {
            StandingDot(standing: standing)
            Text(text ?? standing.label).lineLimit(1).minimumScaleFactor(0.6)
        }
        .tintedPill(standing.tint)
        // Takes its room before the title beside it, so it only shrinks when a whole line is too short.
        .layoutPriority(1)
    }
}

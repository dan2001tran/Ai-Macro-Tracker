import SwiftUI

/// A month grid of days. A day in `marks` gets a dot in its standing's colour and can be tapped;
/// today is tinted and the selected day raised in the accent.
struct MonthCalendar: View {
    var month: Date
    var marks: [String: Standing]
    /// The first day `marks` covers. Earlier ones aren't known to be empty.
    var loadedFrom: String
    @Binding var selection: String?
    var calendar: Calendar = .current
    @ScaledMetric(relativeTo: .subheadline) private var dayDiameter: CGFloat = 32
    @ScaledMetric(relativeTo: .subheadline) private var cellHeight: CGFloat = 46

    var body: some View {
        VStack(spacing: 6) {
            HStack(spacing: 0) {
                ForEach(Array(weekdaySymbols.enumerated()), id: \.offset) { _, symbol in
                    Text(symbol)
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity)
                }
            }
            .accessibilityHidden(true)
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 0), count: 7), spacing: 2) {
                ForEach(Array(cells.enumerated()), id: \.offset) { _, key in
                    if let key { cell(key) } else { Color.clear.frame(height: cellHeight) }
                }
            }
        }
        // Seven columns leave about 50 pt a day, so the grid stops growing at the largest standard size.
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
    }

    private func cell(_ key: String) -> some View {
        let date = DayKey.date(key) ?? .now
        let isToday = calendar.isDateInToday(date)
        let isSelected = selection == key
        let mark = marks[key]
        let ink: Color = isSelected ? .white : isToday ? Theme.accent : date > .now ? Color(.tertiaryLabel) : .primary
        let fill: Color = isToday ? Theme.accent.opacity(0.12) : .clear
        return Button { selection = key } label: {
            VStack(spacing: 3) {
                Text("\(calendar.component(.day, from: date))")
                    .font(.subheadline.monospacedDigit().weight(isSelected || isToday ? .bold : .regular))
                    .foregroundStyle(ink)
                    .frame(width: dayDiameter, height: dayDiameter)
                    .background {
                        if isSelected { Circle().gem() } else { Circle().fill(fill) }
                    }
                Circle().fill(mark?.tint ?? .clear).frame(width: 5, height: 5)
            }
            .frame(maxWidth: .infinity, minHeight: cellHeight)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(mark == nil && !isToday)
        .accessibilityLabel(DayKey.title(key))
        .accessibilityValue(mark?.label ?? (key < loadedFrom ? "Not loaded" : "Nothing logged"))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    /// Blank leading cells up to the month's first weekday, then one key per day.
    private var cells: [String?] {
        guard let start = calendar.dateInterval(of: .month, for: month)?.start,
              let count = calendar.range(of: .day, in: .month, for: month)?.count else { return [] }
        let lead = (calendar.component(.weekday, from: start) - calendar.firstWeekday + 7) % 7
        let days: [String?] = (0..<count).map { offset in
            calendar.date(byAdding: .day, value: offset, to: start).map(DayKey.string)
        }
        return Array(repeating: nil, count: lead) + days
    }

    private var weekdaySymbols: [String] {
        let symbols = calendar.veryShortStandaloneWeekdaySymbols
        let first = calendar.firstWeekday - 1
        return Array(symbols[first...] + symbols[..<first])
    }
}

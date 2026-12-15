import SwiftUI

struct TodayView: View {
    @Environment(AppModel.self) private var model
    @State private var editing: EntryEditorView.Mode?
    @State private var actionError: String?

    var body: some View {
        NavigationStack {
            Group {
                if let day = model.day {
                    dayContent(day)
                } else if let error = model.error {
                    ContentUnavailableView {
                        Label("Can't load this day", systemImage: "wifi.exclamationmark")
                    } description: {
                        Text(error)
                    } actions: {
                        Button("Try Again") { Task { await model.load() } }
                    }
                } else {
                    ProgressView()
                }
            }
            .background(GlowBackground())
            .navigationTitle(model.dateTitle)
            .navigationSubtitle(subtitle)
            .toolbar {
                ToolbarItemGroup(placement: .topBarLeading) {
                    Button("Previous day", systemImage: "chevron.left") { model.shift(days: -1) }
                    Button("Next day", systemImage: "chevron.right") { model.shift(days: 1) }
                        .disabled(model.dateTitle == "Today")
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Add food", systemImage: "plus") { editing = .add(date: model.date, prefill: nil) }
                }
            }
            .sheet(item: $editing) { mode in EntryEditorView(mode: mode) }
            .alert("Couldn't save", isPresented: Binding(get: { actionError != nil }, set: { if !$0 { actionError = nil } })) {
                Button("OK") {}
            } message: {
                Text(actionError ?? "")
            }
        }
    }

    private var subtitle: String {
        guard let d = DayKey.date(model.date) else { return "" }
        let date = d.formatted(.dateTime.weekday(.abbreviated).month(.abbreviated).day())
        let titled = model.dateTitle == date  // older days use the date itself as the title
        guard let n = model.day?.entries.count else { return titled ? "" : date }
        let count = "\(n) \(n == 1 ? "entry" : "entries")"
        return titled ? count : "\(date) · \(count)"
    }

    private func dayContent(_ day: Day) -> some View {
        ScrollView {
            VStack(spacing: 12) {
                if let targets = day.targets {
                    SummaryPanel(date: day.date, totals: day.totals, targets: targets)
                } else {
                    totalsOnly(day.totals)
                }
                loggedList(day)
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 20)
        }
        .refreshable { await model.load() }
    }

    private func loggedList(_ day: Day) -> some View {
        VStack(spacing: 0) {
            HStack {
                Text("Logged")
                Spacer()
                Text("\(day.totals.kcal.kcalText) kcal").monospaced()
            }
            .font(.caption)
            .foregroundStyle(.secondary)
            .padding(.horizontal, 18)
            .padding(.vertical, 11)
            Divider()
            if day.entries.isEmpty {
                ContentUnavailableView {
                    Label("Nothing logged yet", systemImage: "fork.knife")
                } description: {
                    Text("Tell Claude what you ate, or add it here.")
                } actions: {
                    Button("Add Food") { editing = .add(date: day.date, prefill: nil) }
                }
            } else {
                ForEach(day.entries) { entry in
                    Button { editing = .edit(entry) } label: { EntryRow(entry: entry) }
                        .buttonStyle(.plain)
                        .contextMenu {
                            Button("Delete", systemImage: "trash", role: .destructive) {
                                Task { actionError = await model.perform { api in try await api.delete(entry.id) } }
                            }
                        }
                    if entry.id != day.entries.last?.id { Divider().padding(.leading, 18) }
                }
            }
        }
        .glassCard()
    }

    private func totalsOnly(_ t: Macros) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("\(t.kcal.kcalText) kcal")
                .font(.system(.largeTitle, design: .monospaced, weight: .medium))
            Text("\(t.protein_g.macroText)P  \(t.carbs_g.macroText)C  \(t.fat_g.macroText)F")
                .font(.subheadline.monospaced())
                .foregroundStyle(.secondary)
            NavigationLink("Set daily targets") { TargetsView() }
                .font(.subheadline)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(18)
        .glassCard()
    }
}

/// Calories and protein side by side, each with its standing; carbs and fat as a quiet row beneath.
struct SummaryPanel: View {
    var date: String
    var totals: Macros
    var targets: Macros
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        VStack(spacing: 0) {
            if dynamicTypeSize.isAccessibilitySize {
                VStack(spacing: 0) {
                    calories
                    Divider()
                    protein
                }
            } else {
                HStack(spacing: 0) {
                    calories
                    Divider()
                    protein
                }
                .fixedSize(horizontal: false, vertical: true)
            }
            Divider()
            HStack(spacing: 0) {
                Minor(title: "Carbs", eaten: totals.carbs_g, target: targets.carbs_g)
                Divider()
                Minor(title: "Fat", eaten: totals.fat_g, target: targets.fat_g)
            }
            .fixedSize(horizontal: false, vertical: true)
        }
        .glassCard()
    }

    private var calories: some View {
        Stat(title: "Calories", unit: "kcal", eaten: totals.kcal, target: targets.kcal,
             standing: .calories(eaten: totals.kcal, target: targets.kcal))
    }

    private var protein: some View {
        Stat(title: "Protein", unit: "g", eaten: totals.protein_g, target: targets.protein_g,
             standing: .protein(eaten: totals.protein_g, target: targets.protein_g,
                                dayFraction: Standing.dayFraction(for: date)))
    }

    private struct Stat: View {
        var title: String
        var unit: String
        var eaten: Double
        var target: Double
        var standing: Standing

        var body: some View {
            let left = target - eaten
            VStack(alignment: .leading, spacing: 0) {
                HStack {
                    Text(title).font(.footnote).foregroundStyle(.secondary)
                    Spacer()
                    StandingPill(standing: standing)
                }
                HStack(alignment: .firstTextBaseline, spacing: 5) {
                    Text(unit == "kcal" ? abs(left).kcalText : abs(left).macroText)
                        .font(.system(.largeTitle, design: .monospaced, weight: .medium))
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                        .layoutPriority(1)
                    Text(left >= 0 ? "\(unit) left" : "\(unit) over")
                        .font(.caption.monospaced())
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                }
                .padding(.top, 12)
                Text(unit == "kcal" ? "\(eaten.kcalText) / \(target.kcalText)" : "\(eaten.macroText) / \(target.macroText)")
                    .font(.caption.monospaced())
                    .foregroundStyle(.secondary)
                    .padding(.top, 8)
                AccentLine(fraction: target > 0 ? eaten / target : 0)
                    .padding(.top, 12)
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .combine)
        }
    }

    private struct Minor: View {
        var title: String
        var eaten: Double
        var target: Double

        var body: some View {
            HStack {
                Text(title).foregroundStyle(.secondary)
                Spacer()
                Text("\(eaten.macroText) / \(target.macroText)").monospaced()
            }
            .font(.footnote)
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .accessibilityElement(children: .combine)
        }
    }
}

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
                Text("\(entry.eaten.protein_g.macroText)P \(entry.eaten.carbs_g.macroText)C \(entry.eaten.fat_g.macroText)F")
                    .font(.caption2.monospaced())
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 11)
        .contentShape(Rectangle())
    }

    private var servingText: String {
        let qty = entry.quantity == 1 ? "" : "\(entry.quantity.macroText) × "
        return qty + (entry.serving.isEmpty ? "1 serving" : entry.serving)
    }
}

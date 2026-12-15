import SwiftUI

struct TodayView: View {
    @Environment(AppModel.self) private var model
    @State private var editing: EntryEditorView.Mode?
    @State private var actionError: String?

    var body: some View {
        NavigationStack {
            Group {
                if let day = model.day {
                    dayList(day)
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
            .navigationTitle(model.dateTitle)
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

    private func dayList(_ day: Day) -> some View {
        List {
            Section {
                if let targets = day.targets {
                    SummaryView(totals: day.totals, targets: targets)
                } else {
                    totalsOnly(day.totals)
                }
            }

            Section("Logged") {
                if day.entries.isEmpty {
                    ContentUnavailableView {
                        Label("Nothing logged yet", systemImage: "fork.knife")
                    } description: {
                        Text("Tell Claude what you ate, or add it here.")
                    } actions: {
                        Button("Add Food") { editing = .add(date: day.date, prefill: nil) }
                    }
                    .listRowBackground(Color.clear)
                } else {
                    ForEach(day.entries) { entry in
                        Button { editing = .edit(entry) } label: { EntryRow(entry: entry) }
                            .buttonStyle(.plain)
                    }
                    .onDelete { offsets in
                        let ids = offsets.map { day.entries[$0].id }
                        Task {
                            actionError = await model.perform { api in
                                for id in ids { try await api.delete(id) }
                            }
                        }
                    }
                }
            }
        }
        .refreshable { await model.load() }
    }

    private func totalsOnly(_ t: Macros) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("\(t.kcal.kcalText) kcal")
                .font(.title.weight(.semibold).monospacedDigit())
            Text("P \(t.protein_g.macroText)  ·  C \(t.carbs_g.macroText)  ·  F \(t.fat_g.macroText) g")
                .foregroundStyle(.secondary)
                .font(.subheadline.monospacedDigit())
            NavigationLink("Set daily targets") { TargetsView() }
                .font(.subheadline)
        }
        .padding(.vertical, 4)
    }
}

/// Calories left, then one labeled gauge per macro. Numbers carry the information; the bars just make it scannable.
struct SummaryView: View {
    var totals: Macros
    var targets: Macros

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            let left = targets.kcal - totals.kcal
            VStack(alignment: .leading, spacing: 2) {
                Text(left >= 0 ? "\(left.kcalText) kcal left" : "\((-left).kcalText) kcal over")
                    .font(.title.weight(.semibold).monospacedDigit())
                    .foregroundStyle(left >= 0 ? Color.primary : Color.red)
                Text("\(totals.kcal.kcalText) of \(targets.kcal.kcalText) eaten")
                    .font(.subheadline.monospacedDigit())
                    .foregroundStyle(.secondary)
            }
            MacroGauge(label: "Protein", eaten: totals.protein_g, target: targets.protein_g, tint: .blue)
            MacroGauge(label: "Carbs", eaten: totals.carbs_g, target: targets.carbs_g, tint: .orange)
            MacroGauge(label: "Fat", eaten: totals.fat_g, target: targets.fat_g, tint: .purple)
        }
        .padding(.vertical, 6)
    }
}

struct MacroGauge: View {
    var label: String
    var eaten: Double
    var target: Double
    var tint: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(label).font(.subheadline.weight(.medium))
                Spacer()
                Text("\(eaten.macroText) / \(target.macroText) g")
                    .font(.subheadline.monospacedDigit())
                    .foregroundStyle(.secondary)
            }
            ProgressView(value: min(eaten, target), total: max(target, 1))
                .tint(eaten > target ? .red : tint)
        }
        .accessibilityElement(children: .combine)
    }
}

struct EntryRow: View {
    var entry: Entry

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            VStack(alignment: .leading, spacing: 2) {
                Text(entry.name)
                Text(servingText)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 2) {
                Text("\(entry.eaten.kcal.kcalText) kcal")
                    .monospacedDigit()
                Text("\(entry.eaten.protein_g.macroText)P \(entry.eaten.carbs_g.macroText)C \(entry.eaten.fat_g.macroText)F")
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)
            }
        }
        .contentShape(Rectangle())
    }

    private var servingText: String {
        let qty = entry.quantity == 1 ? "" : "\(entry.quantity.macroText) × "
        return qty + (entry.serving.isEmpty ? "1 serving" : entry.serving)
    }
}

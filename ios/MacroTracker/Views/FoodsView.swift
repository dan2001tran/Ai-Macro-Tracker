import SwiftUI

/// Everything logged before, most-logged first. Swipe to log one serving again; tap to adjust first.
struct FoodsView: View {
    @Environment(AppModel.self) private var model
    @State private var foods: [SavedFood] = []
    @State private var query = ""
    @State private var error: String?
    @State private var loaded = false
    @State private var editing: EntryEditorView.Mode?
    @State private var actionError: String?

    var body: some View {
        NavigationStack {
            Group {
                if let error {
                    ContentUnavailableView {
                        Label("Can't load foods", systemImage: "wifi.exclamationmark")
                    } description: {
                        Text(error)
                    } actions: {
                        Button("Try Again") { Task { await load() } }
                    }
                } else if loaded && foods.isEmpty {
                    ContentUnavailableView(
                        query.isEmpty ? "No saved foods yet" : "No matches",
                        systemImage: "list.bullet.rectangle",
                        description: Text(query.isEmpty ? "Anything you log shows up here so you can log it again in one swipe." : "Try a shorter search.")
                    )
                } else {
                    List(foods) { food in
                        Button { editing = .add(date: model.date, prefill: food) } label: { FoodRow(food: food) }
                            .buttonStyle(.plain)
                            .swipeActions(edge: .trailing) {
                                Button("Log", systemImage: "plus") { Task { await log(food) } }
                                    .tint(.accentColor)
                            }
                    }
                }
            }
            .navigationTitle("Foods")
            .searchable(text: $query, prompt: "Search foods you've eaten")
            .task(id: query) { await load() }
            .refreshable { await load() }
            .sheet(item: $editing) { mode in EntryEditorView(mode: mode) }
            .alert("Couldn't log", isPresented: Binding(get: { actionError != nil }, set: { if !$0 { actionError = nil } })) {
                Button("OK") {}
            } message: {
                Text(actionError ?? "")
            }
        }
    }

    private func load() async {
        guard let api = model.api else { return }
        do {
            foods = try await api.foods(query: query)
            error = nil
        } catch {
            self.error = error.localizedDescription
        }
        loaded = true
    }

    private func log(_ food: SavedFood) async {
        let input = EntryInput(name: food.name, serving: food.serving, quantity: 1, kcal: food.kcal,
                               protein_g: food.protein_g, carbs_g: food.carbs_g, fat_g: food.fat_g, note: nil, date: model.date)
        actionError = await model.perform { api in _ = try await api.create(input) }
        if actionError == nil { await load() }
    }
}

struct FoodRow: View {
    var food: SavedFood

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            VStack(alignment: .leading, spacing: 2) {
                Text(food.name)
                Text(food.serving.isEmpty ? "1 serving" : food.serving)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 2) {
                Text("\(food.kcal.kcalText) kcal").monospacedDigit()
                Text("\(food.protein_g.macroText)P \(food.carbs_g.macroText)C \(food.fat_g.macroText)F")
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)
            }
        }
        .contentShape(Rectangle())
    }
}

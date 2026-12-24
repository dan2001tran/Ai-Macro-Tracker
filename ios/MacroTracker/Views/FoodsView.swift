import SwiftUI

/// Everything logged before, most-logged first. The plus logs one serving again; tap a row to adjust first.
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
                } else if !loaded {
                    ProgressView()
                } else if foods.isEmpty {
                    ContentUnavailableView(
                        query.isEmpty ? "No saved foods yet" : "No matches",
                        systemImage: "list.bullet.rectangle",
                        description: Text(query.isEmpty ? "Anything you log shows up here so you can log it again with one tap." : "Try a shorter search.")
                    )
                } else {
                    ScrollView {
                        VStack(spacing: 10) {
                            CaptionRow(query.isEmpty ? "Most logged" : "Matches", loose: true) {
                                Text(foods.count == 1 ? "1 food" : "\(foods.count) foods")
                            }
                            FormSection {
                                ForEach(foods) { food in
                                    HStack(spacing: 12) {
                                        Button { editing = .add(date: model.date, prefill: food) } label: { FoodRow(food: food) }
                                            .buttonStyle(.plain)
                                        GlassIconButton("Log \(food.name)", systemImage: "plus") { Task { await log(food) } }
                                            .padding(.trailing, 12)
                                    }
                                }
                            }
                        }
                        .padding(.horizontal, 20)
                        .padding(.bottom, 20)
                    }
                }
            }
            .background(GlowBackground())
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
            if Task.isCancelled { return }
            self.error = error.localizedDescription
        }
        loaded = true
    }

    private func log(_ food: SavedFood) async {
        let input = EntryInput(name: food.name, serving: food.serving, quantity: 1, kcal: food.kcal,
                               protein_g: food.protein_g, carbs_g: food.carbs_g, fat_g: food.fat_g, note: nil, date: model.date, meal: .at())
        actionError = await model.perform { api in _ = try await api.create(input) }
        if actionError == nil { await load() }
    }
}

struct FoodRow: View {
    var food: SavedFood
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        // At accessibility sizes the name and the numbers can't share a line without breaking
        // words and cutting off the macro split, so the numbers go under the name.
        let stacked = dynamicTypeSize.isAccessibilitySize
        let layout = stacked ? AnyLayout(VStackLayout(alignment: .leading, spacing: 6))
                             : AnyLayout(HStackLayout(alignment: .firstTextBaseline))
        layout {
            VStack(alignment: .leading, spacing: 2) {
                Text(food.name).font(.subheadline.weight(.medium))
                Text(food.serving.isEmpty ? "1 serving" : food.serving).font(.caption).foregroundStyle(.secondary)
            }
            if !stacked { Spacer() }
            VStack(alignment: stacked ? .leading : .trailing, spacing: 2) {
                Text(food.kcal.kcalText).font(.subheadline.monospaced())
                MacroSplit(protein: food.protein_g, carbs: food.carbs_g, fat: food.fat_g)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.leading, 16)
        .padding(.vertical, 11)
        .contentShape(Rectangle())
    }
}

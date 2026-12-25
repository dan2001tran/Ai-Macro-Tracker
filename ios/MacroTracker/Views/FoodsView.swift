import SwiftUI

/// Everything logged before, most-logged first. The plus logs one serving again; tap a row to adjust first.
/// An iPhone Duo open on its side has room for the day being logged to, beside the list.
struct FoodsView: View {
    @Environment(AppModel.self) private var model
    @State private var foods: [SavedFood] = []
    @State private var query = ""
    @State private var error: String?
    /// The search `foods` answers, which lags `query` while a reply is on its way. Nil before the first.
    @State private var answered: String?
    @State private var editing: EntryEditorView.Mode?
    @State private var actionError: String?
    @State private var twoColumns = false
    @State private var settingTargets = false

    var body: some View {
        NavigationStack {
            Group {
                if twoColumns {
                    DayPanes { results } secondary: { loggingTo }
                } else if error == nil, !foods.isEmpty {
                    ScrollView {
                        results
                            .screenMargin()
                            .padding(.bottom, 20)
                    }
                } else {
                    results.clearOfFold()
                }
            }
            .background(GlowBackground())
            .tracksTwoColumns($twoColumns)
            .navigationTitle("Foods")
            .searchable(text: $query, prompt: "Search foods")
            .task(id: query) { await load() }
            .refreshable {
                await load()
                if twoColumns { await model.load() }
            }
            .navigationDestination(isPresented: $settingTargets) { TargetsView() }
            .sheet(item: $editing) { mode in EntryEditorView(mode: mode) }
            .alert("Couldn't log", isPresented: Binding(get: { actionError != nil }, set: { if !$0 { actionError = nil } })) {
                Button("OK") {}
            } message: {
                Text(actionError ?? "")
            }
        }
    }

    /// The foods found, or why there are none.
    @ViewBuilder
    private var results: some View {
        if let error {
            LoadErrorView(title: "Can't load foods", message: error) { await load() }
        } else if answered == nil {
            ProgressView().frame(maxWidth: .infinity, maxHeight: .infinity)
        } else if foods.isEmpty {
            ContentUnavailableView(
                answered == "" ? "No saved foods yet" : "No matches",
                systemImage: "list.bullet.rectangle",
                description: Text(answered == "" ? "Anything you log shows up here so you can log it again with one tap." : "Try a shorter search.")
            )
        } else {
            VStack(spacing: 10) {
                CaptionRow(answered == "" ? "Most logged" : "Matches", loose: true) {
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
        }
    }

    /// The day a plus logs to, named, with its totals so far.
    private var loggingTo: some View {
        VStack(spacing: 10) {
            CaptionRow(model.dateTitle, loose: true) {
                Text(DayKey.subtitle(model.date, entries: model.day?.entries.count))
            }
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isHeader)
            .accessibilityIdentifier("foods-day")
            DayTotals(date: model.date, day: model.day, outline: model.outline, isLoading: model.day == nil && model.error == nil,
                      onSetTargets: { settingTargets = true })
                .environment(\.dayValues, model.day == nil ? .blank : .loaded)
            if let error = model.error {
                DayErrorCard(hasDay: model.day != nil, message: error) { await model.load() }
            }
        }
    }

    private func load() async {
        guard let api = model.api else { return }
        let query = query
        do {
            let found = try await api.foods(query: query)
            guard query == self.query else { return }
            foods = found
            answered = query
            error = nil
        } catch {
            if Task.isCancelled || query != self.query { return }
            self.error = error.localizedDescription
        }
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

    var body: some View {
        FoodLine(name: food.name, serving: food.serving.isEmpty ? "1 serving" : food.serving,
                 macros: Macros(kcal: food.kcal, protein_g: food.protein_g, carbs_g: food.carbs_g, fat_g: food.fat_g))
            .padding(.leading, 16)
            .contentShape(Rectangle())
    }
}

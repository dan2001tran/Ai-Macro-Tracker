import SwiftUI

/// Add or edit one entry. Macros are per serving; quantity scales them.
struct EntryEditorView: View {
    enum Mode: Identifiable {
        case add(date: String, prefill: SavedFood?)
        case edit(Entry)

        var id: String {
            switch self {
            case .add(let date, let food): "add-\(date)-\(food?.id ?? "")"
            case .edit(let e): "edit-\(e.id)"
            }
        }
    }

    let mode: Mode
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss

    @State private var name = ""
    @State private var serving = ""
    @State private var quantity = 1.0
    @State private var kcal: Double?
    @State private var protein: Double?
    @State private var carbs: Double?
    @State private var fat: Double?
    @State private var note = ""
    @State private var saving = false
    @State private var error: String?
    @State private var confirmingDelete = false

    private var canSave: Bool {
        !name.trimmingCharacters(in: .whitespaces).isEmpty && quantity > 0 && kcal != nil && protein != nil && carbs != nil && fat != nil
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Food", text: $name)
                    TextField("Serving, e.g. 1 sandwich (~250g)", text: $serving)
                    LabeledContent("Servings") {
                        TextField("1", value: $quantity, format: .number)
                            .keyboardType(.decimalPad)
                            .multilineTextAlignment(.trailing)
                    }
                }
                Section("Per serving") {
                    macroField("Calories", $kcal, unit: "kcal")
                    macroField("Protein", $protein, unit: "g")
                    macroField("Carbs", $carbs, unit: "g")
                    macroField("Fat", $fat, unit: "g")
                }
                if quantity != 1, let kcal, let protein, let carbs, let fat {
                    Section("Eaten (\(quantity.macroText) servings)") {
                        Text("\((kcal * quantity).kcalText) kcal  ·  \((protein * quantity).macroText)P  \((carbs * quantity).macroText)C  \((fat * quantity).macroText)F")
                            .monospacedDigit()
                            .foregroundStyle(.secondary)
                    }
                }
                Section("Note") {
                    TextField("Optional", text: $note, axis: .vertical)
                }
                if case .edit(let e) = mode {
                    Section {
                        Button("Delete Entry", role: .destructive) { confirmingDelete = true }
                            .disabled(saving)
                            .confirmationDialog("Delete this entry?", isPresented: $confirmingDelete, titleVisibility: .visible) {
                                Button("Delete", role: .destructive) { Task { await delete(e.id) } }
                                Button("Cancel", role: .cancel) {}
                            }
                    }
                }
                if let error {
                    Section { Text(error).foregroundStyle(.red) }
                }
            }
            .scrollContentBackground(.hidden)
            .background(GlowBackground())
            .navigationTitle(isEdit ? "Edit Entry" : "Add Food")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { Task { await save() } }
                        .disabled(!canSave || saving)
                }
            }
            .interactiveDismissDisabled(saving)
            .onAppear(perform: populate)
        }
    }

    private var isEdit: Bool { if case .edit = mode { true } else { false } }

    private func macroField(_ label: String, _ value: Binding<Double?>, unit: String) -> some View {
        LabeledContent(label) {
            HStack(spacing: 4) {
                TextField("0", value: value, format: .number)
                    .keyboardType(.decimalPad)
                    .multilineTextAlignment(.trailing)
                Text(unit).foregroundStyle(.secondary)
            }
        }
    }

    private func populate() {
        switch mode {
        case .add(_, let food?):
            name = food.name; serving = food.serving
            kcal = food.kcal; protein = food.protein_g; carbs = food.carbs_g; fat = food.fat_g
        case .add:
            break
        case .edit(let e):
            name = e.name; serving = e.serving; quantity = e.quantity
            kcal = e.kcal; protein = e.protein_g; carbs = e.carbs_g; fat = e.fat_g
            note = e.note ?? ""
        }
    }

    private func save() async {
        guard let kcal, let protein, let carbs, let fat else { return }
        saving = true
        defer { saving = false }
        let trimmedNote = note.trimmingCharacters(in: .whitespacesAndNewlines)
        let date: String? = if case .add(let d, _) = mode { d } else { nil }
        let input = EntryInput(name: name.trimmingCharacters(in: .whitespaces), serving: serving.trimmingCharacters(in: .whitespaces),
                               quantity: quantity, kcal: kcal, protein_g: protein, carbs_g: carbs, fat_g: fat,
                               note: trimmedNote.isEmpty ? nil : trimmedNote, date: date)
        let mode = mode
        error = await model.perform { api in
            switch mode {
            case .add:
                _ = try await api.create(input)
            case .edit(let e):
                _ = try await api.update(e.id, input)
            }
        }
        if error == nil { dismiss() }
    }

    private func delete(_ id: Int) async {
        saving = true
        defer { saving = false }
        error = await model.perform { api in try await api.delete(id) }
        if error == nil { dismiss() }
    }
}

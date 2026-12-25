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
    @State private var quantity: Double? = 1
    @State private var kcal: Double?
    @State private var protein: Double?
    @State private var carbs: Double?
    @State private var fat: Double?
    @State private var note = ""
    @State private var meal = Meal.at()
    @State private var saving = false
    @State private var error: String?
    @State private var confirmingDelete = false

    private var canSave: Bool {
        !name.trimmingCharacters(in: .whitespaces).isEmpty && (quantity ?? 0) > 0 && kcal != nil && protein != nil && carbs != nil && fat != nil
    }

    var body: some View {
        NavigationStack {
            GlassForm {
                FormHint(isEdit ? "Tap a box to change it." : "Tap a box to type in it.")
                VStack(spacing: 12) {
                    TextInput(label: "Food", text: $name, prompt: "e.g. Greek yogurt", font: .title3.weight(.semibold))
                    TextInput(label: "Serving", text: $serving, prompt: "e.g. 1 sandwich (~250g)")
                }
                FieldGroup("Per serving") {
                    MacroInputs(kcal: $kcal, protein: $protein, carbs: $carbs, fat: $fat)
                }
                VStack(alignment: .leading, spacing: 8) {
                    QuantityStepper(label: "Servings", value: $quantity)
                    if let quantity, quantity != 1, let kcal, let protein, let carbs, let fat {
                        Text("Eaten · \((kcal * quantity).kcalText) kcal · \((protein * quantity).macroText)P \((carbs * quantity).macroText)C \((fat * quantity).macroText)F")
                            .font(.footnote.monospaced())
                            .foregroundStyle(.secondary)
                            .padding(.horizontal, 4)
                    }
                }
                // Below the numbers: above them it pushed protein, carbs and fat under the keyboard.
                FieldGroup("Meal") {
                    GlassSegments(options: Meal.allCases, selection: $meal, title: \.title)
                }
                TextInput(label: "Note", text: $note, prompt: "Optional", axis: .vertical)
                if case .edit(let e) = mode {
                    FormButton("Delete Entry", role: .destructive) { confirmingDelete = true }
                        .disabled(saving)
                        .confirmationDialog("Delete this entry?", isPresented: $confirmingDelete, titleVisibility: .visible) {
                            Button("Delete", role: .destructive) { Task { await delete(e.id) } }
                            Button("Cancel", role: .cancel) {}
                        }
                }
                if let error { FormError(message: error) }
            }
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
        .modifier(PinnedBar())
    }

    /// Keeps Cancel and Save in a bar of their own on a closed iPhone Duo, where they otherwise
    /// scroll off the top with the form.
    private struct PinnedBar: ViewModifier {
        func body(content: Content) -> some View {
            if #available(iOS 27.1, *) { content.toolbarVerticalBehavior(.disabled) } else { content }
        }
    }

    private var isEdit: Bool { if case .edit = mode { true } else { false } }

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
            meal = e.group
        }
    }

    private func save() async {
        guard let quantity, let kcal, let protein, let carbs, let fat else { return }
        saving = true
        defer { saving = false }
        let trimmedNote = note.trimmingCharacters(in: .whitespacesAndNewlines)
        let date: String? = if case .add(let d, _) = mode { d } else { nil }
        let input = EntryInput(name: name.trimmingCharacters(in: .whitespaces), serving: serving.trimmingCharacters(in: .whitespaces),
                               quantity: quantity, kcal: kcal, protein_g: protein, carbs_g: carbs, fat_g: fat,
                               note: trimmedNote.isEmpty ? nil : trimmedNote, date: date, meal: meal)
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

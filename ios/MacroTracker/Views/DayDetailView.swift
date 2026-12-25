import SwiftUI

/// An earlier day opened from History: the same totals and entries as Today, editable in place.
struct DayDetailView: View {
    var date: String
    @Environment(AppModel.self) private var model
    /// This screen's own day, loaded by the same rules as Today's. Writes go through `model`, so Today reloads too.
    @State private var shown = AppModel()
    @State private var editing: EntryEditorView.Mode?
    @State private var actionError: String?

    var body: some View {
        DayContent(
            date: date,
            day: shown.day,
            error: shown.error,
            outline: model.outline,
            onRetry: { await load() },
            onAdd: { editing = .add(date: date, prefill: nil) },
            onEdit: { editing = .edit($0) },
            onDelete: { entry in Task { await delete(entry) } }
        )
        .refreshable { await load() }
        .background(GlowBackground())
        .navigationTitle(DayKey.title(date))
        .navigationSubtitle(DayKey.subtitle(date, entries: shown.day?.entries.count))
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button("Add food", systemImage: "plus") { editing = .add(date: date, prefill: nil) }
            }
        }
        .sheet(item: $editing, onDismiss: { Task { await load() } }) { mode in EntryEditorView(mode: mode) }
        .alert("Couldn't save", isPresented: Binding(get: { actionError != nil }, set: { if !$0 { actionError = nil } })) {
            Button("OK") {}
        } message: {
            Text(actionError ?? "")
        }
        .task { await load() }
    }

    private func load() async {
        shown.api = model.api
        shown.date = date
        await shown.load()
    }

    private func delete(_ entry: Entry) async {
        actionError = await model.perform { api in try await api.delete(entry.id) }
        await load()
    }
}

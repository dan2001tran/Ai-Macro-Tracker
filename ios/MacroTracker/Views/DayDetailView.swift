import SwiftUI

/// An earlier day opened from History: the same totals and entries as Today, editable in place.
/// History owns the editor sheet, so folding an iPhone Duo can't take a half-typed entry with this screen.
struct DayDetailView: View {
    var date: String
    /// Counts the edits made from History. A new one reloads this day.
    var revision: Int
    @Binding var editing: EntryEditorView.Mode?
    var onEdited: () -> Void
    /// Called when another screen covers this one, so folding keeps showing it.
    var onCovered: () -> Void
    @Environment(AppModel.self) private var model
    /// This screen's own day, loaded by the same rules as Today's. Writes go through `model`, so Today reloads too.
    @State private var shown = AppModel()
    @State private var actionError: String?
    @State private var settingTargets = false

    var body: some View {
        DayContent(
            date: date,
            day: shown.day,
            error: shown.error,
            outline: model.outline,
            onRetry: { await load() },
            onSetTargets: { settingTargets = true; onCovered() },
            onAdd: { editing = .add(date: date, prefill: nil) },
            onEdit: { editing = .edit($0) },
            onDelete: { entry in Task { await delete(entry) } }
        )
        // One column even where the display has room for two: this screen is itself one side of a split.
        .environment(\.horizontalSizeClass, .compact)
        .refreshable { await load() }
        .background(GlowBackground())
        .navigationTitle(DayKey.title(date))
        .navigationSubtitle(DayKey.subtitle(date, entries: shown.day?.entries.count))
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button("Add food", systemImage: "plus") { editing = .add(date: date, prefill: nil) }
            }
        }
        .alert("Couldn't save", isPresented: Binding(get: { actionError != nil }, set: { if !$0 { actionError = nil } })) {
            Button("OK") {}
        } message: {
            Text(actionError ?? "")
        }
        .navigationDestination(isPresented: $settingTargets) { TargetsView() }
        .onChange(of: settingTargets) { if !settingTargets { onEdited() } }
        .task(id: revision) { await load() }
    }

    private func load() async {
        shown.api = model.api
        shown.date = date
        await shown.load()
    }

    private func delete(_ entry: Entry) async {
        actionError = await model.perform { api in try await api.delete(entry.id) }
        onEdited()
    }
}

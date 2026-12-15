import SwiftUI

/// An earlier day opened from History: the same totals and entries as Today, editable in place.
struct DayDetailView: View {
    var date: String
    @Environment(AppModel.self) private var model
    @State private var day: Day?
    @State private var error: String?
    @State private var editing: EntryEditorView.Mode?
    @State private var actionError: String?

    var body: some View {
        Group {
            if let day {
                ScrollView {
                    DayContent(
                        day: day,
                        onAdd: { editing = .add(date: date, prefill: nil) },
                        onEdit: { editing = .edit($0) },
                        onDelete: { entry in Task { await delete(entry) } }
                    )
                    .padding(.horizontal, 20)
                    .padding(.bottom, 20)
                }
                .refreshable { await load() }
            } else if let error {
                LoadErrorView(title: "Can't load this day", message: error) { await load() }
            } else {
                ProgressView()
            }
        }
        .background(GlowBackground())
        .navigationTitle(DayKey.title(date))
        .navigationSubtitle(DayKey.subtitle(date, entries: day?.entries.count))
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
        guard let api = model.api else { error = APIError.notConfigured.localizedDescription; return }
        do {
            day = try await api.day(date)
            error = nil
        } catch {
            self.error = error.localizedDescription
        }
    }

    private func delete(_ entry: Entry) async {
        actionError = await model.perform { api in try await api.delete(entry.id) }
        await load()
    }
}

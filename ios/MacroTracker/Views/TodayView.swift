import SwiftUI

struct TodayView: View {
    @Environment(AppModel.self) private var model
    @State private var editing: EntryEditorView.Mode?
    @State private var actionError: String?

    var body: some View {
        NavigationStack {
            Group {
                if let day = model.day {
                    ScrollView {
                        DayContent(
                            day: day,
                            onAdd: { editing = .add(date: day.date, prefill: nil) },
                            onEdit: { editing = .edit($0) },
                            onDelete: { entry in
                                Task { actionError = await model.perform { api in try await api.delete(entry.id) } }
                            }
                        )
                        .padding(.horizontal, 20)
                        .padding(.bottom, 20)
                    }
                    .refreshable { await model.load() }
                } else if let error = model.error {
                    LoadErrorView(title: "Can't load this day", message: error) { await model.load() }
                } else {
                    ProgressView()
                }
            }
            .background(GlowBackground())
            .navigationTitle(model.dateTitle)
            .navigationSubtitle(DayKey.subtitle(model.date, entries: model.day?.entries.count))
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
}

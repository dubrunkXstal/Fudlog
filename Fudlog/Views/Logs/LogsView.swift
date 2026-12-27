import SwiftUI

struct LogsView: View {
    @Bindable var model: LogsViewModel
    private var storage = StorageService()
    @AppStorage("showsFiber") private var showsFiber = false
    @Environment(\.calendar) private var calendar
    @State private var editingEntry: FoodEntry?
    @State private var showSaveError = false

    private func entryEditor(_ entry: FoodEntry) -> some View {
        let rates = storage.calculator.editorRates(for: entry)
        return EntryEditor(entry: entry, rates: rates, numberField: plainNumberField, makeEntry: { name, weight, mode, rates in
            storage.calculator.makeEntry(name: name, weight: weight, per100g: mode, rates: rates)
        }, save: storage.update)
    }

    private func deleteEntries(withIDs ids: Set<UUID>) {
        do {
            try storage.deleteEntries(withIDs: ids)
        } catch {
            showSaveError = true
        }
    }

    var body: some View {
        let entries = (try? storage.loadEntries()) ?? []
        let groups = Dictionary(grouping: entries) { entry in
            entry.loggedAt.map { calendar.startOfDay(for: $0) }
        }
        let today = calendar.startOfDay(for: .now)
        let history = groups.keys.filter { ($0 ?? .distantPast) < today }
            .sorted { ($0 ?? .distantPast) < ($1 ?? .distantPast) }
        let days = (model.showsHistory ? history : []) + [today]
        let previousEntryID = history.last.flatMap { groups[$0]?.last?.id }
        return ScrollViewReader { proxy in
            List {
                ForEach(days, id: \.self) { day in
                    let entries = groups[day] ?? []
                    let summary = DailySummaryView(entries: entries, day: day, goals: storage.goalsForDay(day, entries: entries))
                        .textCase(nil)
                        .listRowInsets(EdgeInsets())
                    Section {
                        if model.showsHistory {
                            summary.id(day ?? Date.distantPast)
                        }
                        if entries.isEmpty {
                            Text("No entries today")
                                .foregroundStyle(.secondary)
                        }
                        ForEach(entries) { entry in
                            FoodEntryRow(entry: entry, showsFiber: showsFiber, nutrientText: storage.calculator.nutrientText)
                            .swipeActions(edge: .leading, allowsFullSwipe: false) {
                                Button("Edit", systemImage: "pencil") { editingEntry = entry }
                                    .tint(.blue)
                            }
                            .listRowInsets(EdgeInsets(top: 8, leading: 16, bottom: 8, trailing: 16))
                        }
                        .onDelete { offsets in
                            deleteEntries(withIDs: Set(offsets.map { entries[$0].id }))
                        }
                    } header: {
                        if !model.showsHistory {
                            summary
                        }
                    }
                }
            }
            .scrollBounceBehavior(.always, axes: .vertical)
            .onScrollGeometryChange(for: Bool.self) { geometry in
                geometry.contentOffset.y + geometry.contentInsets.top < -60
            } action: { _, pulledPastThreshold in
                if pulledPastThreshold {
                    model.showsHistory = true
                }
            }
            .onScrollGeometryChange(for: Bool.self) { geometry in
                let bottomOffset = max(
                    -geometry.contentInsets.top,
                    geometry.contentSize.height + geometry.contentInsets.bottom - geometry.containerSize.height
                )
                return geometry.contentOffset.y > bottomOffset + 60
            } action: { _, pulledPastBottom in
                if pulledPastBottom {
                    model.showsHistory = false
                }
            }
            .listStyle(.plain)
            .contentMargins(.horizontal, 0, for: .scrollContent)
            .task(id: model.requestedLogDay) {
                guard let day = model.requestedLogDay else { return }
                await Task.yield()
                guard !Task.isCancelled else { return }
                proxy.scrollTo(day, anchor: .top)
                model.requestedLogDay = nil
            }
            .onChange(of: model.showsHistory) { _, isShowing in
                guard isShowing, let previousEntryID else { return }
                proxy.scrollTo(previousEntryID, anchor: .top)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .safeAreaInset(edge: .bottom) {
            EntryForm(model: model, showSaveError: $showSaveError)
        }
        .sheet(item: $editingEntry) { entry in
            entryEditor(entry)
        }
        .alert("Couldn’t save changes", isPresented: $showSaveError) {
            Button("OK") {}
        }
    }
}

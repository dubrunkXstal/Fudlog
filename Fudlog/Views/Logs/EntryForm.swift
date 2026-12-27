import SwiftUI

struct EntryForm: View {
    @Bindable var model: LogsViewModel
    private var storage = StorageService()
    @AppStorage("showsFiber") private var showsFiber = false
    @Environment(\.calendar) private var calendar
    @Binding var showSaveError: Bool
    @FocusState private var focusedInput: Input?
    private enum Input { case name, weight }

    private var portionEntry: FoodEntry? {
        model.portionEntry(calculator: storage.calculator, showsFiber: showsFiber)
    }

    private func saveEntry() {
        guard let entry = portionEntry else { return }
        do {
            try storage.append(entry)
            model.clearForm()
            focusedInput = nil
        } catch {
            showSaveError = true
        }
    }

    private var suggestions: [RepositoryFood] {
        let query = RepositoryFood.nameKey(model.name)
        guard !query.isEmpty else { return [] }
        return ((try? storage.loadRepository()) ?? []).filter { RepositoryFood.nameKey($0.name).contains(query) }
    }

    var body: some View {
        VStack {
            let matches = focusedInput == .name ? suggestions : []
            if !matches.isEmpty {
                SuggestionsView(suggestions: matches, showsFiber: showsFiber) { food in
                    model.selectFood(food)
                    focusedInput = .weight
                }
            }
            HStack(spacing: 8) {
                TextField("Name", text: $model.name)
                    .focused($focusedInput, equals: .name)
                    .onChange(of: model.name) { _, value in
                        if let selectedFood = model.selectedFood, RepositoryFood.nameKey(value) != RepositoryFood.nameKey(selectedFood.name) {
                            model.selectedFood = nil
                        }
                    }
                    .roundedInputField()
                numberField("Weight (g)", text: $model.weight)
                    .focused($focusedInput, equals: .weight)
                    .frame(idealWidth: 85, maxWidth: 100)
            }
            HStack(spacing: 8) {
                numberField("Calories", text: $model.cal)
                numberField("Protein", text: $model.protein)
                numberField("Fats", text: $model.fats)
                numberField("Carbs", text: $model.carbs)
                if showsFiber { numberField("Fiber (g)", text: $model.fiber) }
            }
            HStack(spacing: 4) {
                Toggle("per 100g", isOn: $model.per100g)
                    .toggleStyle(.switch)
                    .font(.caption2)
                    .fixedSize()
                Spacer(minLength: 0)
                DatePicker("Entry date", selection: Binding(
                    get: { model.entryDate ?? calendar.startOfDay(for: .now) },
                    set: { model.entryDate = $0 }
                ), in: ...Date.now, displayedComponents: .date)
                .datePickerStyle(.compact)
                .labelsHidden()
                .controlSize(.small)
                Spacer(minLength: 0)
                Button("Save Entry", action: saveEntry)
                    .roundedActionButton()
                    .disabled(portionEntry == nil)
            }
        }
        .padding()
        .onAppear {
            if model.selectedFood != nil { focusedInput = .weight }
        }
    }
}

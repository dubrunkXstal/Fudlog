import SwiftUI

struct EntryEditor<Field: View>: View {
    let entry: FoodEntry
    let initialRates: NutrientRates
    let numberField: (LocalizedStringKey, Binding<String>) -> Field
    let makeEntry: (String, String, Bool, NutrientRates) -> FoodEntry?
    let save: (FoodEntry) throws -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var name: String
    @State private var weight: String
    @State private var per100g: Bool
    @State private var rates: NutrientRates
    @State private var saveFailed = false

    init(entry: FoodEntry, rates: NutrientRates, numberField: @escaping (LocalizedStringKey, Binding<String>) -> Field,
         makeEntry: @escaping (String, String, Bool, NutrientRates) -> FoodEntry?, save: @escaping (FoodEntry) throws -> Void) {
        self.entry = entry
        self.initialRates = rates
        self.numberField = numberField
        self.makeEntry = makeEntry
        self.save = save
        _name = State(initialValue: entry.name)
        _weight = State(initialValue: entry.weight)
        _per100g = State(initialValue: entry.per100g ?? true)
        _rates = State(initialValue: rates)
    }

    private var updatedEntry: FoodEntry? {
        guard var updated = makeEntry(name, weight, per100g, rates) else { return nil }
        updated.id = entry.id
        updated.loggedAt = entry.loggedAt
        updated.goals = entry.goals
        if weight == entry.weight && per100g == (entry.per100g ?? true) {
            if rates.calories == initialRates.calories { updated.calories = entry.calories }
            if rates.protein == initialRates.protein { updated.protein = entry.protein }
            if rates.fats == initialRates.fats { updated.fats = entry.fats }
            if rates.carbs == initialRates.carbs { updated.carbs = entry.carbs }
            if rates.fiberText == initialRates.fiberText { updated.fiber = entry.fiber }
        }
        return updated
    }

    private func numericRow(_ title: LocalizedStringKey, _ binding: Binding<String>) -> some View {
        LabeledContent(title) { numberField(title, binding) }
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    LabeledContent("Name") {
                        TextField("Name", text: $name)
                            .textFieldStyle(.plain)
                    }
                    numericRow("Weight (g)", $weight)
                }
                NutritionFields(per100g: $per100g, rates: $rates, numberField: numberField)
            }
            .multilineTextAlignment(.trailing)
            .navigationTitle("Edit entry")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button {
                        dismiss()
                    } label: {
                        Text("Cancel")
                            .fixedSize(horizontal: true, vertical: false)
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        guard let updatedEntry else { return }
                        do {
                            try save(updatedEntry)
                            dismiss()
                        } catch {
                            saveFailed = true
                        }
                    }
                    .roundedActionButton()
                    .disabled(updatedEntry == nil)
                }
            }
            .alert("Couldn’t save changes", isPresented: $saveFailed) {
                Button("OK") {}
            }
        }
    }
}

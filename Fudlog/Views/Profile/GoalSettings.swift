import SwiftUI

struct GoalSettings<Field: View>: View {
    let goals: DailyGoals
    let numberField: (LocalizedStringKey, Binding<String>) -> Field
    let save: (DailyGoals) throws -> Void
    let locale: Locale
    @State private var calories: String
    @State private var protein: String
    @State private var fats: String
    @State private var carbs: String
    @State private var fiber: String
    @State private var saveFailed = false

    init(goals: DailyGoals, locale: Locale, numberField: @escaping (LocalizedStringKey, Binding<String>) -> Field,
         save: @escaping (DailyGoals) throws -> Void) {
        self.goals = goals
        self.locale = locale
        self.numberField = numberField
        self.save = save
        func display(_ value: Double) -> String {
            value.formatted(.number.locale(locale).grouping(.never).precision(.significantDigits(1...17)))
        }
        _calories = State(initialValue: display(goals.calories))
        _protein = State(initialValue: display(goals.protein))
        _fats = State(initialValue: display(goals.fats))
        _carbs = State(initialValue: display(goals.carbs))
        _fiber = State(initialValue: goals.fiber.map(display) ?? "")
    }

    private var draft: DailyGoals {
        func positive(_ input: String) -> Double? {
            let text = input.replacingOccurrences(of: ",", with: ".")
                .replacingOccurrences(of: locale.decimalSeparator ?? ".", with: ".")
                .map { $0.wholeNumberValue.map(String.init) ?? String($0) }.joined()
            guard let value = Double(text), value.isFinite, value > 0 else { return nil }
            return value
        }
        return DailyGoals(calories: positive(calories) ?? goals.calories,
                          protein: positive(protein) ?? goals.protein,
                          fats: positive(fats) ?? goals.fats,
                          carbs: positive(carbs) ?? goals.carbs,
                          fiber: fiber.isEmpty ? nil : (positive(fiber) ?? goals.fiber))
    }

    var body: some View {
        Section {
            goalField("Calories (kcal)", $calories)
            goalField("Protein (g)", $protein)
            goalField("Fat (g)", $fats)
            goalField("Carbs (g)", $carbs)
            goalField("Fiber (g, optional)", $fiber)
        } footer: {
            Text("Goals must be greater than zero. Changes apply to today and future days. Earlier days keep their goals.")
        }
        .onChange(of: draft) { _, updated in
            guard updated != goals else { return }
            do { try save(updated) } catch { saveFailed = true }
        }
        .alert("Couldn’t save goals", isPresented: $saveFailed) {
            Button("OK") {}
        }
    }

    private func goalField(_ title: LocalizedStringKey, _ binding: Binding<String>) -> some View {
        LabeledContent(title) {
            numberField(title, binding)
                .multilineTextAlignment(.trailing)
        }
    }
}

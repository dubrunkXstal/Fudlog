import SwiftUI

struct NutritionFields<Field: View>: View {
    @Binding var per100g: Bool
    @Binding var rates: NutrientRates
    let numberField: (LocalizedStringKey, Binding<String>) -> Field

    private func numericRow(_ title: LocalizedStringKey, _ binding: Binding<String>) -> some View {
        LabeledContent(title) { numberField(title, binding) }
    }

    var body: some View {
        Section(per100g ? "Nutrition per 100 g" : "Nutrition per portion") {
            Toggle("per 100g", isOn: $per100g)
                .toggleStyle(.switch)
            numericRow("Calories (kcal)", $rates.calories)
            numericRow("Protein (g)", $rates.protein)
            numericRow("Fat (g)", $rates.fats)
            numericRow("Carbs (g)", $rates.carbs)
            numericRow("Fiber (g)", $rates.fiberText)
        }
    }
}

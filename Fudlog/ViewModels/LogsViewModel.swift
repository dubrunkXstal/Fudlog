import Foundation
import Observation

@Observable
final class LogsViewModel {
    var selectedFood: RepositoryFood?
    var per100g = true
    var entryDate: Date?
    var showsHistory = false
    var requestedLogDay: Date?
    var name = ""
    var weight = ""
    var cal = ""
    var protein = ""
    var fats = ""
    var carbs = ""
    var fiber = ""

    func selectFood(_ food: RepositoryFood) {
        selectedFood = food
        name = food.name
        per100g = food.per100g
        cal = food.rates.calories
        protein = food.rates.protein
        fats = food.rates.fats
        carbs = food.rates.carbs
        fiber = food.rates.fiberText
    }

    func clearForm() {
        entryDate = nil
        selectedFood = nil
        name = ""
        weight = ""
        cal = ""
        protein = ""
        fats = ""
        carbs = ""
        fiber = ""
    }

    func portionEntry(calculator: NutritionCalculator, showsFiber: Bool) -> FoodEntry? {
        let rates = NutrientRates(
            calories: cal, protein: protein, fats: fats, carbs: carbs,
            fiber: showsFiber || selectedFood != nil ? fiber : nil
        )
        return calculator.makeEntry(
            name: name, weight: weight, per100g: per100g, rates: rates, entryDate: entryDate
        )
    }
}

import Foundation

struct FoodComponent: Identifiable, Codable {
    var id = UUID()
    var name = ""
    var per100g = true
    var weight = ""
    var rates = NutrientRates(calories: "", protein: "", fats: "", carbs: "", fiber: nil)
}

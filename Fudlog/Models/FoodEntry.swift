import Foundation

struct FoodEntry: Codable, Identifiable, Equatable {
    var id = UUID()
    var per100g: Bool?
    var rates: NutrientRates?
    var goals: DailyGoals?
    var loggedAt: Date?
    let name: String
    let weight: String
    var calories: String
    var protein: String
    var fats: String
    var carbs: String
    var fiber: String?
    var fiberText: String {
        get { fiber ?? "" }
        set { fiber = newValue }
    }
}

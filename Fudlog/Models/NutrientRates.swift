import Foundation

struct NutrientRates: Codable, Equatable {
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

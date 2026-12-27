import Foundation

struct DailyGoals: Codable, Equatable {
    var calories: Double = 1800
    var protein: Double = 100
    var fats: Double = 70
    var carbs: Double = 240
    var fiber: Double?
}

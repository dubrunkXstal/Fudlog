import SwiftUI

struct DailySummaryView: View {
    let entries: [FoodEntry]
    let day: Date?
    let goals: DailyGoals
    @AppStorage("showsFiber") private var showsFiber = false
    @AppStorage("dailyGoalsEnabled") private var dailyGoalsEnabled = true
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.locale) private var locale

    var body: some View {
        func sum(_ field: KeyPath<FoodEntry, String>) -> Double {
            NutritionCalculator(locale: locale).nutrientSum(entries, field: field)
        }

        func goalTotal(_ field: KeyPath<FoodEntry, String>, goal: Double) -> Text {
            let total = sum(field)
            return Text(total, format: .number.precision(.fractionLength(0...2)))
                .foregroundStyle(!dailyGoalsEnabled || day == nil ? Color.primary : goalColor(colorScheme, for: total, goal: goal))
        }

        return VStack(alignment: .leading, spacing: 4) {
            Group {
                if let day {
                    Text(day, format: .dateTime.year().month(.wide).day())
                        .foregroundStyle(Color.primary)
                } else {
                    Text("Undated entries")
                }
            }
            .font(.headline)
            nutrientColumns(showsFiber, Text("kcal"), Text("Protein (g)"), Text("Fat (g)"), Text("Carbs (g)"), Text("Fiber (g)"))
                .font(.caption)
            nutrientColumns(showsFiber,
                goalTotal(\.calories, goal: goals.calories),
                goalTotal(\.protein, goal: goals.protein),
                goalTotal(\.fats, goal: goals.fats),
                goalTotal(\.carbs, goal: goals.carbs),
                goals.fiber.map { goalTotal(\.fiberText, goal: $0) } ?? Text(sum(\.fiberText), format: .number.precision(.fractionLength(0...2)))
            )
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, 8)
        .padding(.horizontal, 16)
        .background(colorScheme == .dark ? Color(white: 0.17) : Color(white: 0.91))
    }
}

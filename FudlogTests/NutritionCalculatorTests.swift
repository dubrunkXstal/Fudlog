import Foundation
import Testing
@testable import Fudlog

@MainActor
struct NutritionCalculatorTests {
    let calculator = NutritionCalculator(locale: Locale(identifier: "en_US"))
    let rates = NutrientRates(calories: "150", protein: "10", fats: "", carbs: "0", fiber: "2.5")

    @Test func scalesPerHundredGrams() throws {
        let entry = try #require(calculator.makeEntry(name: "Food", weight: "50", per100g: true, rates: rates))
        #expect(entry.calories == "75")
        #expect(entry.protein == "5")
        #expect(entry.fiber == "1.25")
        #expect(entry.fats.isEmpty)
        #expect(entry.carbs == "0")
    }

    @Test func fixedPortionNeedsNoWeight() throws {
        let entry = try #require(calculator.makeEntry(name: "Food", weight: "", per100g: false, rates: rates))
        #expect(entry.calories == "150")
        #expect(!calculator.repositoryFood(for: entry).per100g)
    }

    @Test(arguments: ["", "-1", "invalid"])
    func rejectsInvalidWeight(_ weight: String) {
        #expect(calculator.makeEntry(name: "Food", weight: weight, per100g: true, rates: rates) == nil)
    }

    @Test func roundsLocalizedInput() {
        #expect(calculator.nutrientText("12,346") == "12.35")
        #expect(calculator.nutrientText("12.340") == "12.34")
    }

    @Test func aggregatesIngredientsAndPreservesThem() throws {
        let a = FoodComponent(weight: "150", rates: rates)
        var b = FoodComponent(name: "B", per100g: false, weight: "50", rates: rates)
        var food = RepositoryFood(name: "Meal", rates: rates, per100g: false, components: [a, b])
        let result = try #require(calculator.validatedFood(food))
        #expect(result.per100g)
        #expect(result.rates.calories == "187.5")
        let data = try JSONEncoder().encode(result)
        let copy = try JSONDecoder().decode(RepositoryFood.self, from: data)
        #expect(copy.components?.count == 2)
        #expect(copy.components?.first?.name.isEmpty == false)
        b.weight = ""
        food.components = [a, b]
        let portion = try #require(calculator.validatedFood(food))
        #expect(!portion.per100g)
        #expect(portion.rates.calories == "375")
    }
}

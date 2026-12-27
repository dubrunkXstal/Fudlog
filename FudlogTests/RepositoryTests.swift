import Foundation
import Testing
@testable import Fudlog

@MainActor
struct RepositoryTests {
    let calculator = NutritionCalculator(locale: Locale(identifier: "en_US"))

    private func food(_ name: String, _ calories: String, fiber: String? = nil) -> RepositoryFood {
        let rates = NutrientRates(calories: calories, protein: "", fats: "", carbs: "", fiber: fiber)
        return RepositoryFood(name: name, rates: rates, per100g: true)
    }

    @Test func normalizesNamesAndNumbers() {
        let first = food(" Café   milk ", "50.0")
        let second = food("CAFE milk", "50")
        #expect(calculator.foodKey(first) == calculator.foodKey(second))
    }

    @Test func distinguishesVariants() {
        let key = calculator.foodKey(food("Milk", "50"))
        #expect(key != calculator.foodKey(food("Milk", "60")))
        #expect(key != calculator.foodKey(food("Milk", "50", fiber: "0")))
        var portion = food("Milk", "50")
        portion.per100g = false
        #expect(key != calculator.foodKey(portion))
    }

    @Test func weightedPortionsReuseTheSameFood() throws {
        var foods: [RepositoryFood] = []
        for grams in [100, 200] {
            let rates = food("Milk", String(grams / 2)).rates
            let entry = try #require(calculator.makeEntry(name: "Milk", weight: String(grams), per100g: false, rates: rates))
            calculator.addToRepository(entry, foods: &foods)
        }
        #expect(foods.count == 1)
        #expect(foods.first?.rates.calories == "50")
    }

    @Test func cyclesSortWithMissingValuesLast() {
        let model = RepositoryViewModel()
        let foods = [food("B", "9"), food("A", ""), food("C", "100")]
        func names() -> [String] {
            model.sortedFoods(foods, showsFiber: true, calculator: calculator).map(\.name)
        }
        model.cycleSort(\.calories)
        #expect(names() == ["C", "B", "A"])
        model.cycleSort(\.calories)
        #expect(names() == ["B", "C", "A"])
        model.cycleSort(\.calories)
        #expect(names() == ["A", "B", "C"])
    }
}

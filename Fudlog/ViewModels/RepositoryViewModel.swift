import Foundation
import Observation

@Observable
final class RepositoryViewModel {
    typealias NutrientField = KeyPath<NutrientRates, String>
    var repositorySearch = ""
    var sortField: NutrientField?
    var descending = true

    func cycleSort(_ field: NutrientField) {
        if sortField != field {
            sortField = field
            descending = true
        } else if descending {
            descending = false
        } else {
            sortField = nil
        }
    }

    func sortedFoods(_ foods: [RepositoryFood], showsFiber: Bool, calculator: NutritionCalculator) -> [RepositoryFood] {
        let alphabetical = foods.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
        guard let sortField, showsFiber || sortField != \.fiberText else { return alphabetical }

        // Stable sorting preserves alphabetical order for ties and keeps missing values last.
        return alphabetical.map { food in
            (food, Double(calculator.normalizedNumber(food.rates[keyPath: sortField])))
        }.sorted { lhs, rhs in
            guard let left = lhs.1 else { return false }
            guard let right = rhs.1 else { return true }
            return descending ? left > right : left < right
        }.map { $0.0 }
    }
}

import Foundation

struct NutritionCalculator {
    var locale: Locale = .autoupdatingCurrent

    func makeEntry(name: String, weight: String, per100g: Bool, rates: NutrientRates, entryDate: Date? = nil) -> FoodEntry? {
        let rates = roundedRates(rates)
        let (cal, protein, fats, carbs) = (rates.calories, rates.protein, rates.fats, rates.carbs)
        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedName.isEmpty else { return nil }

        let nutrients = [cal, protein, fats, carbs, rates.fiberText]
        let grams = Double(normalizedNumber(weight))
        if !weight.isEmpty || (per100g && nutrients.contains(where: { !$0.isEmpty })) {
            guard let grams, grams.isFinite, grams >= 0 else { return nil }
        }

        func total(_ input: String) -> String? {
            if input.isEmpty { return "" }
            guard let value = Double(normalizedNumber(input)), value.isFinite, value >= 0 else { return nil }
            guard per100g else { return input }
            guard let grams else { return nil }
            let result = value * (grams / 100)
            guard result.isFinite else { return nil }
            return formattedNutrient(result)
        }

        guard let calories = total(cal), let proteinTotal = total(protein),
              let fatTotal = total(fats), let carbTotal = total(carbs),
              let fiberTotal = total(rates.fiberText) else { return nil }
        return FoodEntry(per100g: per100g, rates: rates, loggedAt: entryDate ?? .now, name: trimmedName, weight: weight, calories: calories,
                         protein: proteinTotal, fats: fatTotal, carbs: carbTotal, fiber: fiberTotal)
    }

    struct FoodKey: Hashable {
        let name: String
        let per100g: Bool
        let nutrients: [Double?]
    }

    func foodKey(_ food: RepositoryFood) -> FoodKey {
        let rates = food.rates
        let values = [rates.calories, rates.protein, rates.fats, rates.carbs, rates.fiberText]
        return FoodKey(name: RepositoryFood.nameKey(food.name), per100g: food.per100g,
                       nutrients: values.map { Double(normalizedNumber($0)) })
    }

    func addToRepository(_ entry: FoodEntry, foods: inout [RepositoryFood]) {
        let food = repositoryFood(for: entry)
        let key = foodKey(food)
        guard !key.name.isEmpty, !foods.contains(where: { foodKey($0) == key }) else { return }
        foods.append(food)
    }

    // Older entries may have only portion totals, without the original per-100-g rates.
    func editorRates(for entry: FoodEntry) -> NutrientRates {
        func rate(_ total: String) -> String {
            guard let grams = Double(normalizedNumber(entry.weight)), grams > 0,
                  let amount = Double(normalizedNumber(total)) else { return "" }
            return formattedNutrient(amount / grams * 100)
        }
        return entry.rates ?? NutrientRates(calories: rate(entry.calories), protein: rate(entry.protein),
                                                fats: rate(entry.fats), carbs: rate(entry.carbs), fiber: rate(entry.fiberText))
    }

    func repositoryFood(for entry: FoodEntry) -> RepositoryFood {
        if entry.per100g != false, let rates = entry.rates {
            return RepositoryFood(name: entry.name, rates: rates, per100g: true)
        }
        let grams = Double(normalizedNumber(entry.weight)) ?? 0
        func rate(_ total: String) -> String {
            guard grams > 0, let amount = Double(normalizedNumber(total)) else { return total }
            return formattedNutrient(amount / grams * 100)
        }
        let rates = NutrientRates(calories: rate(entry.calories), protein: rate(entry.protein),
                                  fats: rate(entry.fats), carbs: rate(entry.carbs), fiber: rate(entry.fiberText))
        return RepositoryFood(name: entry.name, rates: rates, per100g: grams > 0)
    }

    func validatedFood(_ draft: RepositoryFood) -> RepositoryFood? {
        var food = draft
        food.name = draft.name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !food.name.isEmpty else { return nil }
        if var components = draft.components {
            guard !components.isEmpty else { return nil }
            let fields: [WritableKeyPath<NutrientRates, String>] = [
                \.calories, \.protein, \.fats, \.carbs, \.fiberText
            ]
            var totals = Array<Double?>(repeating: nil, count: fields.count)
            var weight = 0.0
            var hasAllWeights = true
            for index in components.indices {
                var part = components[index]
                part.name = part.name.trimmingCharacters(in: .whitespacesAndNewlines)
                if part.name.isEmpty {
                    part.name = String(localized: "Ingredient \(index + 1)")
                }
                var multiplier = 1.0
                if part.weight.isEmpty && !part.per100g {
                    hasAllWeights = false
                } else {
                    guard let grams = Double(normalizedNumber(part.weight)), grams.isFinite, grams > 0 else { return nil }
                    weight += grams
                    if part.per100g { multiplier = grams / 100 }
                }
                part.rates = roundedRates(part.rates)
                for (offset, field) in fields.enumerated() {
                    let input = part.rates[keyPath: field]
                    if input.isEmpty { continue }
                    guard let value = Double(normalizedNumber(input)), value.isFinite, value >= 0 else { return nil }
                    totals[offset] = (totals[offset] ?? 0) + value * multiplier
                }
                components[index] = part
            }
            // Without a complete weight, only the combined portion can be calculated.
            guard weight.isFinite else { return nil }
            food.components = components
            food.per100g = hasAllWeights
            for (offset, field) in fields.enumerated() {
                if let total = totals[offset] {
                    let value = hasAllWeights ? total / weight * 100 : total
                    guard value.isFinite else { return nil }
                    food.rates[keyPath: field] = formattedNutrient(value)
                } else {
                    food.rates[keyPath: field] = ""
                }
            }
            return food
        }
        let rates = draft.rates
        for value in [rates.calories, rates.protein, rates.fats, rates.carbs, rates.fiberText] where !value.isEmpty {
            guard let number = Double(normalizedNumber(value)), number.isFinite, number >= 0 else { return nil }
        }
        food.rates = roundedRates(rates)
        return food
    }

    func nutrientSum(_ entries: [FoodEntry], field: KeyPath<FoodEntry, String>) -> Double {
        entries.reduce(0) { total, entry in
            guard let value = Double(normalizedNumber(entry[keyPath: field])),
                  value.isFinite, value >= 0 else { return total }
            return total + value
        }
    }
}

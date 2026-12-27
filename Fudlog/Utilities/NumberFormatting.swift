import Foundation

extension NutritionCalculator {
    func normalizedNumber(_ text: String) -> String {
        text.replacingOccurrences(of: ",", with: ".")
            .replacingOccurrences(of: "٫", with: ".")
            .replacingOccurrences(of: locale.decimalSeparator ?? ".", with: ".")
            .map { character in
                if character.isNumber, character.unicodeScalars.allSatisfy(CharacterSet.decimalDigits.contains),
                   let digit = character.wholeNumberValue { return String(digit) }
                return String(character)
            }
            .joined()
    }

    func formattedNutrient(_ number: Double) -> String {
        number.formatted(.number.locale(locale).grouping(.never).precision(.fractionLength(0...2)))
    }

    func nutrientText(_ value: String) -> String {
        guard let number = Double(normalizedNumber(value)), number.isFinite else { return value }
        return formattedNutrient(number)
    }

    func roundedRates(_ rates: NutrientRates) -> NutrientRates {
        NutrientRates(calories: nutrientText(rates.calories), protein: nutrientText(rates.protein),
                      fats: nutrientText(rates.fats), carbs: nutrientText(rates.carbs),
                      fiber: rates.fiber.map(nutrientText))
    }

}

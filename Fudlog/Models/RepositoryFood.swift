import Foundation

struct RepositoryFood: Identifiable, Codable {
    var id = UUID()
    var name: String
    var rates: NutrientRates
    var per100g: Bool
    var addedAt = Date.now
    var components: [FoodComponent]?

    static func nameKey(_ name: String) -> String {
        name.split(whereSeparator: { $0.isWhitespace }).joined(separator: " ")
            .folding(options: [.caseInsensitive, .diacriticInsensitive], locale: Locale(identifier: "en_US_POSIX"))
    }
}

import SwiftUI

struct SuggestionsView: View {
    let suggestions: [RepositoryFood]
    let showsFiber: Bool
    let selectFood: (RepositoryFood) -> Void
    @Environment(\.locale) private var locale

    private func suggestionValue(_ value: String) -> Text {
        Text(verbatim: value.isEmpty ? "–" : NutritionCalculator(locale: locale).nutrientText(value))
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 4) {
                ForEach(suggestions) { food in
                    Button {
                        selectFood(food)
                    } label: {
                        HStack(spacing: 6) {
                            Text(food.name).bold()
                            Group {
                                suggestionValue(food.rates.calories)
                                suggestionValue(food.rates.protein)
                                suggestionValue(food.rates.fats)
                                suggestionValue(food.rates.carbs)
                                if showsFiber {
                                    suggestionValue(food.rates.fiberText)
                                }
                            }
                            .layoutPriority(1)
                        }
                        .font(.subheadline)
                        .lineLimit(1)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .buttonStyle(.bordered)
                    .buttonBorderShape(.capsule)
                    .background(.background, in: Capsule())
                }
            }
        }
        .frame(maxHeight: 150)
        .fixedSize(horizontal: false, vertical: true)
    }
}

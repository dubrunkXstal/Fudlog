import SwiftUI

enum RecipeFocus: Hashable {
    case title
    case name(UUID), weight(UUID), calories(UUID), protein(UUID), fats(UUID), carbs(UUID), fiber(UUID)
}

extension Binding where Value == [FoodComponent] {
    func ingredient(_ snapshot: FoodComponent) -> Binding<FoodComponent> {
        // SwiftUI can still read or write a row while it animates out of the form.
        Binding<FoodComponent>(
            get: { wrappedValue.first { $0.id == snapshot.id } ?? snapshot },
            set: { updated in
                guard let index = wrappedValue.firstIndex(where: { $0.id == snapshot.id }) else { return }
                wrappedValue[index] = updated
            }
        )
    }
}

struct ComponentFields<Field: View>: View {
    @Binding var component: FoodComponent
    let foods: [RepositoryFood]
    let showsFiber: Bool
    let numberField: (LocalizedStringKey, Binding<String>) -> Field
    let position: Int
    @FocusState.Binding var focus: RecipeFocus?

    private var matches: [RepositoryFood] {
        let query = RepositoryFood.nameKey(component.name)
        guard focus == .name(component.id), !query.isEmpty else { return [] }
        return foods.filter { RepositoryFood.nameKey($0.name).contains(query) }
    }

    var body: some View {
        LabeledContent("Name") {
            TextField("Ingredient \(position)", text: $component.name)
                .textFieldStyle(.plain)
                .focused($focus, equals: .name(component.id))
        }
        ForEach(matches) { food in
            Button {
                component.name = food.name
                component.per100g = food.per100g
                component.rates = food.rates
                focus = .weight(component.id)
            } label: {
                HStack(spacing: 6) {
                    Text(food.name).bold()
                    let rates = food.rates
                    Text(verbatim: [rates.calories, rates.protein, rates.fats, rates.carbs, rates.fiberText]
                        .prefix(showsFiber ? 5 : 4)
                        .map { $0.isEmpty ? "–" : $0 }
                        .joined(separator: "  "))
                        .layoutPriority(1)
                }
                .font(.subheadline)
                .lineLimit(1)
            }
            .buttonStyle(.borderless)
            .listRowBackground(Rectangle().fill(.background))
        }
        HStack(spacing: 12) {
            Toggle("100g", isOn: $component.per100g)
                .toggleStyle(.switch)
                .fixedSize()
            numberField("Weight (g)", $component.weight)
                .frame(maxWidth: .infinity)
                .focused($focus, equals: .weight(component.id))
        }
        HStack(spacing: 6) {
            numberField("kcal", $component.rates.calories)
                .focused($focus, equals: .calories(component.id))
            numberField("Protein", $component.rates.protein)
                .focused($focus, equals: .protein(component.id))
            numberField("Fat", $component.rates.fats)
                .focused($focus, equals: .fats(component.id))
            numberField("Carbs", $component.rates.carbs)
                .focused($focus, equals: .carbs(component.id))
            if showsFiber {
                numberField("Fiber", $component.rates.fiberText)
                    .focused($focus, equals: .fiber(component.id))
            }
        }
        .font(.subheadline)
        .multilineTextAlignment(.center)
    }
}

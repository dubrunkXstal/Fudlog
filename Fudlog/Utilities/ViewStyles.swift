import SwiftUI

extension View {
    @ViewBuilder
    func roundedInputField() -> some View {
        let field = textFieldStyle(.plain)
            .padding(.horizontal, 8)
            .padding(.vertical, 7)
        if #available(iOS 26, macOS 26, *) {
            field.glassEffect(.regular, in: Capsule())
        } else {
            field.background(.thinMaterial, in: Capsule())
        }
    }

    @ViewBuilder
    func roundedActionButton(prominent: Bool = true) -> some View {
        if #available(iOS 26, macOS 26, *) {
            if prominent {
                buttonStyle(.glassProminent).buttonBorderShape(.capsule)
            } else {
                buttonStyle(.glass).buttonBorderShape(.capsule)
            }
        } else if prominent {
            buttonStyle(.borderedProminent).buttonBorderShape(.capsule)
        } else {
            buttonStyle(.bordered).buttonBorderShape(.capsule)
        }
    }

    func numberField(_ title: LocalizedStringKey, text: Binding<String>) -> some View {
        plainNumberField(title, text: text).roundedInputField()
    }

    func plainNumberField(_ title: LocalizedStringKey, text: Binding<String>) -> some View {
        return TextField(title, text: Binding(get: { text.wrappedValue }, set: { proposal in
            let normalized = NutritionCalculator().normalizedNumber(proposal)
            if normalized.allSatisfy({ $0.isASCII && ($0.isNumber || $0 == ".") }),
               normalized.filter({ $0 == "." }).count <= 1 {
                text.wrappedValue = proposal
            }
        }))
        #if os(iOS)
        .keyboardType(.decimalPad)
        #endif
        .textFieldStyle(.plain)
    }
}

func nutrientColumns(_ showsFiber: Bool, _ calories: some View, _ protein: some View, _ fat: some View, _ carbs: some View, _ fiber: some View) -> some View {
    HStack(alignment: .top, spacing: 0) {
        calories.frame(maxWidth: .infinity)
        protein.frame(maxWidth: .infinity)
        fat.frame(maxWidth: .infinity)
        carbs.frame(maxWidth: .infinity)
        if showsFiber { fiber.frame(maxWidth: .infinity) }
    }
}

func goalColor(_ colorScheme: ColorScheme, for total: Double, goal: Double) -> Color {
    let ratio = total / goal
    let dark = colorScheme == .dark
    let red = dark ? Color(red: 1, green: 0.48, blue: 0.47) : Color(red: 0.72, green: 0.1, blue: 0.13)
    let green = dark ? Color(red: 0.45, green: 0.86, blue: 0.52) : Color(red: 0.09, green: 0.43, blue: 0.2)
    let yellow = dark ? Color(red: 1, green: 0.85, blue: 0.28) : Color(red: 0.51, green: 0.38, blue: 0)

    // Stay green within 5% of the goal, reaching full red or yellow at 25% away.
    if ratio < 0.95 {
        return green.mix(with: red, by: min(1, (0.95 - ratio) / 0.20))
    }
    return green.mix(with: yellow, by: min(1, max(0, (ratio - 1.05) / 0.20)))
}

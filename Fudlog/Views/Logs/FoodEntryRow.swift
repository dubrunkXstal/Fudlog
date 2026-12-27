import SwiftUI

struct FoodEntryRow: View {
    let entry: FoodEntry
    let showsFiber: Bool
    let nutrientText: (String) -> String
    private let bubbleFraction: CGFloat = 0.9
    @State private var nameInset: CGFloat = 0

    var body: some View {
        VStack(alignment: .leading) {
            HStack {
                Text(entry.name)
                    .padding(.leading, nameInset)
                Spacer(minLength: 8)
                if !entry.weight.isEmpty {
                    Text(verbatim: "|")
                        .foregroundStyle(.secondary)
                        .accessibilityHidden(true)
                    Text("\(entry.weight) grams")
                }
            }
            HStack(alignment: .top, spacing: 0) {
                nutrientBubble(entry.calories)
                    .onGeometryChange(for: CGFloat.self) { geometry in
                        let size = geometry.size
                        let bubbleWidth = size.width * bubbleFraction
                        return (size.width - bubbleWidth + min(bubbleWidth, size.height)) / 2
                    } action: { nameInset = $0 }
                nutrientBubble(entry.protein)
                nutrientBubble(entry.fats)
                nutrientBubble(entry.carbs)
                if showsFiber { nutrientBubble(entry.fiberText) }
            }
        }
    }

    private func nutrientBubble(_ value: String) -> some View {
        Text(verbatim: value.isEmpty ? "—" : nutrientText(value))
            .padding(.horizontal, 10)
            .padding(.vertical, 4)
            .frame(maxWidth: .infinity)
            .background {
                GeometryReader { geometry in
                    Capsule()
                        .fill(.secondary.opacity(0.14))
                        .frame(width: geometry.size.width * bubbleFraction)
                        .frame(maxWidth: .infinity)
                }
            }
    }
}

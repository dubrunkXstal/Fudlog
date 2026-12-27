import SwiftUI

struct CalendarView: View {
    let days: [Date]
    let groups: [Date: [FoodEntry]]
    let openDay: (Date, Bool) -> Void
    private var storage = StorageService()
    @AppStorage("dailyGoalsEnabled") private var dailyGoalsEnabled = true
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.calendar) private var calendar

    private func calendarDay(_ date: Date, entries: [FoodEntry]) -> some View {
        let today = calendar.isDateInToday(date)
        let showGoal = dailyGoalsEnabled && !entries.isEmpty
        let calories = storage.calculator.nutrientSum(entries, field: \.calories)
        let goal = storage.goalsForDay(date, entries: entries).calories
        return Button {
            openDay(date, today)
        } label: {
            VStack(spacing: 3) {
                Text(date, format: .dateTime.day())
                    .font(.body.weight(today ? .bold : .regular))
                    .foregroundStyle(entries.isEmpty ? Color.secondary : Color.primary)
                    .frame(width: 30, height: 30)
                    .overlay {
                        if today { Circle().stroke(Color.accentColor, lineWidth: 1.5) }
                    }
                if dailyGoalsEnabled {
                    Circle()
                        .fill(showGoal ? goalColor(colorScheme, for: calories, goal: goal) : Color.clear)
                        .frame(width: 7, height: 7)
                }
            }
            .frame(maxWidth: .infinity, minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(entries.isEmpty)
        .accessibilityLabel(Text(date, format: .dateTime.weekday(.wide).month(.wide).day().year()))
        .accessibilityValue(showGoal ? Text("\(calories, format: .number.precision(.fractionLength(0...2))) of \(goal, format: .number) kcal") : Text(""))
    }

    var body: some View {
        return Section("Calendar") {
            VStack(spacing: 8) {
                if let first = days.first, let last = days.last {
                    Text(first..<last, format: .interval.month(.abbreviated).day().year())
                        .font(.subheadline.weight(.medium))
                }
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 0), count: 7), spacing: 4) {
                    ForEach(days.prefix(7), id: \.self) { date in
                        Text(date, format: .dateTime.weekday(.short))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    ForEach(days, id: \.self) { date in
                        calendarDay(date, entries: groups[date] ?? [])
                    }
                }
                if dailyGoalsEnabled {
                    Text("Dots show progress toward each day’s calorie goal.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
    }
}

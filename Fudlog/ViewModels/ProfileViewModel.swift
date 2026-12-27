import Foundation

struct ProfileViewModel {
    let calendar: Calendar

    func calendarDays(containing date: Date) -> [Date] {
        guard let week = calendar.dateInterval(of: .weekOfYear, for: date) else { return [] }
        return (-21...6).compactMap { calendar.date(byAdding: .day, value: $0, to: week.start) }
    }

    func entriesByDay(_ entries: [FoodEntry]) -> [Date: [FoodEntry]] {
        var groups: [Date: [FoodEntry]] = [:]
        for entry in entries {
            guard let date = entry.loggedAt else { continue }
            groups[calendar.startOfDay(for: date), default: []].append(entry)
        }
        return groups
    }
}

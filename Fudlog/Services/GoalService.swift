import Foundation

struct GoalService {
    var calendar: Calendar = .autoupdatingCurrent

    // Gregorian civil dates keep day records independent of the current UTC offset.
    func dayKey(_ date: Date) -> String {
        var civilCalendar = Calendar(identifier: .gregorian)
        civilCalendar.timeZone = calendar.timeZone
        let parts = civilCalendar.dateComponents([.year, .month, .day], from: date)
        return "\(parts.year ?? 0)-\(parts.month ?? 0)-\(parts.day ?? 0)"
    }

    struct GoalSchedule: Codable {
        var defaultGoals: DailyGoals
        var days: [String: DailyGoals]
    }

    func goalsForDay(_ date: Date?, entries: [FoodEntry], schedule: GoalSchedule) -> DailyGoals {
        if let date, let goals = schedule.days[dayKey(date)] { return goals }
        // Older app versions stored targets on entries, or used the original defaults.
        if let first = entries.first { return first.goals ?? DailyGoals() }
        return schedule.defaultGoals
    }

    func recordDay(_ date: Date, entries: [FoodEntry], schedule: inout GoalSchedule) {
        let key = dayKey(date)
        guard schedule.days[key] == nil else { return }
        let previous = entries.first { $0.loggedAt.map(dayKey) == key }
        schedule.days[key] = previous.map { $0.goals ?? DailyGoals() } ?? schedule.defaultGoals
    }
}

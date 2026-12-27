import Foundation
import Testing
@testable import Fudlog

@MainActor
struct DailyGoalsTests {
    let service = GoalService()
    let day = Date(timeIntervalSince1970: 1_800_000_000)

    @Test func previousDaysKeepTheirGoals() {
        var schedule = GoalService.GoalSchedule(defaultGoals: DailyGoals(), days: [:])
        service.recordDay(day, entries: [], schedule: &schedule)
        schedule.defaultGoals.calories = 2100
        service.recordDay(day, entries: [], schedule: &schedule)
        #expect(service.goalsForDay(day, entries: [], schedule: schedule).calories == 1800)
        let later = day.addingTimeInterval(172800)
        #expect(service.goalsForDay(later, entries: [], schedule: schedule).calories == 2100)
    }

    @Test func readsLegacyEntriesWithoutDates() throws {
        let data = Data(#"{"id":"D58212D7-C8C0-4055-99E2-9A5EACBA2BC7","name":"Milk","weight":"","calories":"52","protein":"3","fats":"","carbs":""}"#.utf8)
        let entry = try JSONDecoder().decode(FoodEntry.self, from: data)
        let schedule = GoalService.GoalSchedule(defaultGoals: DailyGoals(calories: 2100), days: [:])
        #expect(entry.loggedAt == nil)
        #expect(service.goalsForDay(nil, entries: [entry], schedule: schedule) == DailyGoals())
    }

    @Test func calendarSpansFourWeeks() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.firstWeekday = 2
        let days = ProfileViewModel(calendar: calendar).calendarDays(containing: day)
        #expect(Set(days).count == 28)
        let first = try #require(days.first)
        #expect(calendar.component(.weekday, from: first) == 2)
        #expect(days.suffix(7).contains(calendar.startOfDay(for: day)))
    }
}

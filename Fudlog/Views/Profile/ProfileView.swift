import SwiftUI

struct ProfileView: View {
    let openDay: (Date, Bool) -> Void
    private var storage = StorageService()
    @AppStorage("showsFiber") private var showsFiber = false
    @AppStorage("dailyGoalsEnabled") private var dailyGoalsEnabled = true
    @Environment(\.calendar) private var calendar
    @Environment(\.locale) private var locale

    var body: some View {
        let entries = (try? storage.loadEntries()) ?? []
        let model = ProfileViewModel(calendar: calendar)
        let groups = model.entriesByDay(entries)
        return Form {
            CalendarView(days: model.calendarDays(containing: .now), groups: groups, openDay: openDay)
            Toggle("Show fiber", isOn: $showsFiber)
            Toggle("Daily goals", isOn: $dailyGoalsEnabled)
            if dailyGoalsEnabled {
                let todayEntries = groups[calendar.startOfDay(for: .now)] ?? []
                GoalSettings(goals: storage.goalsForDay(.now, entries: todayEntries), locale: locale,
                             numberField: plainNumberField, save: storage.saveGoalsForToday)
            }
        }
    }
}

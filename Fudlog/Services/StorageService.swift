import SwiftUI

struct StorageService: DynamicProperty {
    @AppStorage("repositoryFoods") private var repositoryData = Data()
    @AppStorage("foodEntries") private var savedData = Data()
    @AppStorage("dailyGoals") private var savedGoals = Data()
    @AppStorage("goalSchedule") private var savedSchedule = Data()
    @AppStorage("repositoryIncludesVariants") private var repositoryIncludesVariants = false
    @AppStorage("roundedNutrientsV1") private var roundedNutrients = false
    @Environment(\.calendar) private var calendar
    @Environment(\.locale) private var locale

    var calculator: NutritionCalculator { NutritionCalculator(locale: locale) }
    private var goals: GoalService { GoalService(calendar: calendar) }
    private typealias GoalSchedule = GoalService.GoalSchedule

    var needsMigration: Bool {
        !roundedNutrients || repositoryData.isEmpty || !repositoryIncludesVariants
    }

    private var currentGoals: DailyGoals {
        (try? JSONDecoder().decode(DailyGoals.self, from: savedGoals)) ?? DailyGoals()
    }

    private func loadSchedule() throws -> GoalSchedule {
        if savedSchedule.isEmpty { return GoalSchedule(defaultGoals: currentGoals, days: [:]) }
        return try JSONDecoder().decode(GoalSchedule.self, from: savedSchedule)
    }

    func goalsForDay(_ date: Date?, entries: [FoodEntry]) -> DailyGoals {
        let schedule = (try? loadSchedule()) ?? GoalSchedule(defaultGoals: currentGoals, days: [:])
        return goals.goalsForDay(date, entries: entries, schedule: schedule)
    }

    func saveGoalsForToday(_ goals: DailyGoals) throws {
        var schedule = try loadSchedule()
        schedule.days[self.goals.dayKey(.now)] = goals
        schedule.defaultGoals = goals
        savedSchedule = try JSONEncoder().encode(schedule)
    }

    func loadEntries() throws -> [FoodEntry] {
        if savedData.isEmpty { return [] }
        return try JSONDecoder().decode([FoodEntry].self, from: savedData)
    }

    func loadRepository() throws -> [RepositoryFood] {
        var foods = repositoryData.isEmpty ? [] : try JSONDecoder().decode([RepositoryFood].self, from: repositoryData)
        guard repositoryData.isEmpty || !repositoryIncludesVariants else { return foods }

        // Preserve existing IDs and timestamps while recovering variants skipped by name-only matching.
        var keys = Set(foods.map(calculator.foodKey))
        for entry in try loadEntries() {
            let food = calculator.repositoryFood(for: entry)
            let key = calculator.foodKey(food)
            if !key.name.isEmpty, keys.insert(key).inserted {
                foods.append(food)
            }
        }
        return foods
    }

    func migrateNutrients() throws {
        var entries = try loadEntries()
        for index in entries.indices {
            entries[index].rates = entries[index].rates.map(calculator.roundedRates)
            entries[index].calories = calculator.nutrientText(entries[index].calories)
            entries[index].protein = calculator.nutrientText(entries[index].protein)
            entries[index].fats = calculator.nutrientText(entries[index].fats)
            entries[index].carbs = calculator.nutrientText(entries[index].carbs)
            entries[index].fiber = entries[index].fiber.map(calculator.nutrientText)
        }

        // Keep the first saved food's ID and timestamp when rounding merges variants.
        var keys = Set<NutritionCalculator.FoodKey>()
        var foods: [RepositoryFood] = []
        for var food in try loadRepository() {
            food.rates = calculator.roundedRates(food.rates)
            if keys.insert(calculator.foodKey(food)).inserted {
                foods.append(food)
            }
        }

        let encodedEntries = try JSONEncoder().encode(entries)
        let encodedFoods = try JSONEncoder().encode(foods)
        savedData = encodedEntries
        repositoryData = encodedFoods
        repositoryIncludesVariants = true
        roundedNutrients = true
    }

    func append(_ entry: FoodEntry) throws {
        guard let date = entry.loggedAt else { return }
        var entries = try loadEntries()
        var schedule = try loadSchedule()
        goals.recordDay(date, entries: entries, schedule: &schedule)
        var foods = try loadRepository()
        calculator.addToRepository(entry, foods: &foods)
        entries.append(entry)
        let encodedSchedule = try JSONEncoder().encode(schedule)
        let encodedEntries = try JSONEncoder().encode(entries)
        let encodedFoods = try JSONEncoder().encode(foods)
        savedSchedule = encodedSchedule
        repositoryData = encodedFoods
        savedData = encodedEntries
    }

    func update(_ entry: FoodEntry) throws {
        var entries = try loadEntries()
        guard let index = entries.firstIndex(where: { $0.id == entry.id }) else {
            throw CocoaError(.fileNoSuchFile)
        }
        entries[index] = entry
        savedData = try JSONEncoder().encode(entries)
    }

    func deleteEntries(withIDs ids: Set<UUID>) throws {
        var entries = try loadEntries()
        entries.removeAll { ids.contains($0.id) }
        savedData = try JSONEncoder().encode(entries)
    }

    func deleteFood(_ food: RepositoryFood) throws {
        let foods = try loadRepository().filter { $0.id != food.id }
        repositoryData = try JSONEncoder().encode(foods)
    }

    func insertFood(_ food: RepositoryFood) throws -> Bool {
        var foods = try loadRepository()
        let key = calculator.foodKey(food)
        guard !foods.contains(where: { calculator.foodKey($0) == key }) else { return false }
        var newFood = food
        newFood.addedAt = .now
        foods.append(newFood)
        repositoryData = try JSONEncoder().encode(foods)
        return true
    }

    func saveFood(_ food: RepositoryFood, confirmingMerge: Bool) throws -> Bool {
        var foods = try loadRepository()
        guard let index = foods.firstIndex(where: { $0.id == food.id }) else {
            throw CocoaError(.fileNoSuchFile)
        }
        let key = calculator.foodKey(food)
        if foods.contains(where: { $0.id != food.id && calculator.foodKey($0) == key }) {
            guard confirmingMerge else { return false }
            foods.remove(at: index)
        } else {
            foods[index] = food
        }
        repositoryData = try JSONEncoder().encode(foods)
        return true
    }
}

import SwiftUI
import Playgrounds

private extension View {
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
}

private struct NutrientRates: Codable, Equatable {
    var calories: String
    var protein: String
    var fats: String
    var carbs: String
    var fiber: String?
    var fiberText: String {
        get { fiber ?? "" }
        set { fiber = newValue }
    }
}

private struct DailyGoals: Codable, Equatable {
    var calories: Double = 1800
    var protein: Double = 100
    var fats: Double = 70
    var carbs: Double = 240
    var fiber: Double?
}

private struct FoodEntry: Codable, Identifiable, Equatable {
    var id = UUID()
    var per100g: Bool?
    var rates: NutrientRates?
    var goals: DailyGoals?
    var loggedAt: Date?
    let name: String
    let weight: String
    var calories: String
    var protein: String
    var fats: String
    var carbs: String
    var fiber: String?
    var fiberText: String {
        get { fiber ?? "" }
        set { fiber = newValue }
    }
}

private struct FoodComponent: Identifiable, Codable {
    var id = UUID()
    var name = ""
    var per100g = true
    var weight = ""
    var rates = NutrientRates(calories: "", protein: "", fats: "", carbs: "", fiber: nil)
}

private struct RepositoryFood: Identifiable, Codable {
    var id = UUID()
    var name: String
    var rates: NutrientRates
    var per100g: Bool
    var addedAt = Date.now
    var components: [FoodComponent]?

    static func nameKey(_ name: String) -> String {
        name.split(whereSeparator: { $0.isWhitespace }).joined(separator: " ")
            .folding(options: [.caseInsensitive, .diacriticInsensitive], locale: Locale(identifier: "en_US_POSIX"))
    }
}

struct ContentView: View {
    private enum Screen {
        case logs, repository, profile
    }

    @AppStorage("repositoryFoods") private var repositoryData = Data()
    @State private var selectedFood: RepositoryFood?
    @FocusState private var focusedInput: Input?
    private enum Input { case name, weight }

    @State private var editingEntry: FoodEntry?
    @State private var editingFood: RepositoryFood?
    @State private var newFoodDraft: RepositoryFood?
    @State private var deletingFood: RepositoryFood?
    @State private var selectedScreen: Screen = .logs
    @State private var per100g = true
    @State private var entryDate: Date?
    @State private var showsHistory = false
    @State private var requestedLogDay: Date?
    @State private var name = ""
    @State private var weight = ""
    @State private var cal = ""
    @State private var protein = ""
    @State private var fats = ""
    @State private var carbs = ""
    @State private var fiber = ""
    @AppStorage("showsFiber") private var showsFiber = false
    @AppStorage("dailyGoalsEnabled") private var dailyGoalsEnabled = true
    
    @AppStorage("foodEntries") private var savedData = Data()
    @State private var showSaveError = false

    @AppStorage("dailyGoals") private var savedGoals = Data()

    private var currentGoals: DailyGoals {
        (try? JSONDecoder().decode(DailyGoals.self, from: savedGoals)) ?? DailyGoals()
    }

    // Gregorian civil dates keep day records independent of the current UTC offset.
    private func dayKey(_ date: Date) -> String {
        var civilCalendar = Calendar(identifier: .gregorian)
        civilCalendar.timeZone = calendar.timeZone
        let parts = civilCalendar.dateComponents([.year, .month, .day], from: date)
        return "\(parts.year ?? 0)-\(parts.month ?? 0)-\(parts.day ?? 0)"
    }

    private struct GoalSchedule: Codable {
        var defaultGoals: DailyGoals
        var days: [String: DailyGoals]
    }

    @AppStorage("goalSchedule") private var savedSchedule = Data()

    private func loadSchedule() throws -> GoalSchedule {
        if savedSchedule.isEmpty { return GoalSchedule(defaultGoals: currentGoals, days: [:]) }
        return try JSONDecoder().decode(GoalSchedule.self, from: savedSchedule)
    }

    private func goalsForDay(_ date: Date?, entries: [FoodEntry]) -> DailyGoals {
        let schedule = try? loadSchedule()
        if let date, let goals = schedule?.days[dayKey(date)] { return goals }
        // Older app versions stored targets on entries, or used the original defaults.
        if let first = entries.first { return first.goals ?? DailyGoals() }
        return schedule?.defaultGoals ?? currentGoals
    }

    private func saveGoalsForToday(_ goals: DailyGoals) throws {
        var schedule = try loadSchedule()
        schedule.days[dayKey(.now)] = goals
        schedule.defaultGoals = goals
        savedSchedule = try JSONEncoder().encode(schedule)
    }

    private func loadEntries() throws -> [FoodEntry] {
        if savedData.isEmpty { return [] }
        return try JSONDecoder().decode([FoodEntry].self, from: savedData)
    }

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.calendar) private var calendar
    @Environment(\.locale) private var locale

    private func normalizedNumber(_ text: String) -> String {
        text.replacingOccurrences(of: ",", with: ".")
            .replacingOccurrences(of: "٫", with: ".")
            .replacingOccurrences(of: locale.decimalSeparator ?? ".", with: ".")
            .map { character in
                if character.isNumber, character.unicodeScalars.allSatisfy(CharacterSet.decimalDigits.contains),
                   let digit = character.wholeNumberValue { return String(digit) }
                return String(character)
            }
            .joined()
    }

    private func numberField(_ title: LocalizedStringKey, text: Binding<String>) -> some View {
        plainNumberField(title, text: text).roundedInputField()
    }

    private func plainNumberField(_ title: LocalizedStringKey, text: Binding<String>) -> some View {
        TextField(title, text: Binding(get: { text.wrappedValue }, set: { proposal in
            let normalized = normalizedNumber(proposal)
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

    private var portionEntry: FoodEntry? {
        makeEntry(name: name, weight: weight, per100g: per100g, rates: NutrientRates(calories: cal, protein: protein, fats: fats, carbs: carbs, fiber: showsFiber || selectedFood != nil ? fiber : nil))
    }

    private func makeEntry(name: String, weight: String, per100g: Bool, rates: NutrientRates) -> FoodEntry? {
        let rates = roundedRates(rates)
        let (cal, protein, fats, carbs) = (rates.calories, rates.protein, rates.fats, rates.carbs)
        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedName.isEmpty else { return nil }

        let nutrients = [cal, protein, fats, carbs, rates.fiberText]
        let grams = Double(normalizedNumber(weight))
        if !weight.isEmpty || (per100g && nutrients.contains(where: { !$0.isEmpty })) {
            guard let grams, grams.isFinite, grams >= 0 else { return nil }
        }

        func total(_ input: String) -> String? {
            if input.isEmpty { return "" }
            guard let value = Double(normalizedNumber(input)), value.isFinite, value >= 0 else { return nil }
            guard per100g else { return input }
            guard let grams else { return nil }
            let result = value * (grams / 100)
            guard result.isFinite else { return nil }
            return formattedNutrient(result)
        }

        guard let calories = total(cal), let proteinTotal = total(protein),
              let fatTotal = total(fats), let carbTotal = total(carbs),
              let fiberTotal = total(rates.fiberText) else { return nil }
        return FoodEntry(per100g: per100g, rates: rates, loggedAt: entryDate ?? .now, name: trimmedName, weight: weight, calories: calories,
                         protein: proteinTotal, fats: fatTotal, carbs: carbTotal, fiber: fiberTotal)
    }

    private func saveEntry() {
        guard let entry = portionEntry, let date = entry.loggedAt else { return }
        do {
            var entries = try loadEntries()
            var schedule = try loadSchedule()
            let key = dayKey(date)
            if schedule.days[key] == nil {
                let legacyEntry = entries.first { $0.loggedAt.map(dayKey) == key }
                schedule.days[key] = legacyEntry.map { $0.goals ?? DailyGoals() } ?? schedule.defaultGoals
                savedSchedule = try JSONEncoder().encode(schedule)
            }
            var foods = try loadRepository()
            addToRepository(entry, foods: &foods)
            entries.append(entry)
            let encodedEntries = try JSONEncoder().encode(entries)
            let encodedFoods = try JSONEncoder().encode(foods)
            repositoryData = encodedFoods
            savedData = encodedEntries
            entryDate = nil
            selectedFood = nil
            focusedInput = nil
            name = ""
            weight = ""
            cal = ""
            protein = ""
            fats = ""
            carbs = ""
            fiber = ""
        } catch {
            showSaveError = true
        }
    }

    @AppStorage("repositoryIncludesVariants") private var repositoryIncludesVariants = false

    private func loadRepository() throws -> [RepositoryFood] {
        var foods = repositoryData.isEmpty ? [] : try JSONDecoder().decode([RepositoryFood].self, from: repositoryData)
        guard repositoryData.isEmpty || !repositoryIncludesVariants else { return foods }

        // Preserve existing IDs and timestamps while recovering variants skipped by name-only matching.
        var keys = Set(foods.map(foodKey))
        for entry in try loadEntries() {
            let food = repositoryFood(for: entry)
            let key = foodKey(food)
            if !key.name.isEmpty, keys.insert(key).inserted {
                foods.append(food)
            }
        }
        return foods
    }

    private struct FoodKey: Hashable {
        let name: String
        let per100g: Bool
        let nutrients: [Double?]
    }

    private func foodKey(_ food: RepositoryFood) -> FoodKey {
        let rates = food.rates
        let values = [rates.calories, rates.protein, rates.fats, rates.carbs, rates.fiberText]
        return FoodKey(name: RepositoryFood.nameKey(food.name), per100g: food.per100g,
                       nutrients: values.map { Double(normalizedNumber($0)) })
    }

    private func addToRepository(_ entry: FoodEntry, foods: inout [RepositoryFood]) {
        let food = repositoryFood(for: entry)
        let key = foodKey(food)
        guard !key.name.isEmpty, !foods.contains(where: { foodKey($0) == key }) else { return }
        foods.append(food)
    }

    private func repositoryFood(for entry: FoodEntry) -> RepositoryFood {
        if entry.per100g != false, let rates = entry.rates {
            return RepositoryFood(name: entry.name, rates: rates, per100g: true)
        }
        let grams = Double(normalizedNumber(entry.weight)) ?? 0
        func rate(_ total: String) -> String {
            guard grams > 0, let amount = Double(normalizedNumber(total)) else { return total }
            return formattedNutrient(amount / grams * 100)
        }
        let rates = NutrientRates(calories: rate(entry.calories), protein: rate(entry.protein),
                                  fats: rate(entry.fats), carbs: rate(entry.carbs), fiber: rate(entry.fiberText))
        return RepositoryFood(name: entry.name, rates: rates, per100g: grams > 0)
    }

    private func formattedNutrient(_ number: Double) -> String {
        number.formatted(.number.locale(locale).grouping(.never).precision(.fractionLength(0...2)))
    }

    private func nutrientText(_ value: String) -> String {
        guard let number = Double(normalizedNumber(value)), number.isFinite else { return value }
        return formattedNutrient(number)
    }

    private func roundedRates(_ rates: NutrientRates) -> NutrientRates {
        NutrientRates(calories: nutrientText(rates.calories), protein: nutrientText(rates.protein),
                      fats: nutrientText(rates.fats), carbs: nutrientText(rates.carbs),
                      fiber: rates.fiber.map(nutrientText))
    }

    @AppStorage("roundedNutrientsV1") private var roundedNutrients = false

    private func migrateNutrients() throws {
        var entries = try loadEntries()
        for index in entries.indices {
            entries[index].rates = entries[index].rates.map(roundedRates)
            entries[index].calories = nutrientText(entries[index].calories)
            entries[index].protein = nutrientText(entries[index].protein)
            entries[index].fats = nutrientText(entries[index].fats)
            entries[index].carbs = nutrientText(entries[index].carbs)
            entries[index].fiber = entries[index].fiber.map(nutrientText)
        }

        // Keep the first saved food's ID and timestamp when rounding merges variants.
        var keys = Set<FoodKey>()
        var foods: [RepositoryFood] = []
        for var food in try loadRepository() {
            food.rates = roundedRates(food.rates)
            if keys.insert(foodKey(food)).inserted {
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

    private func suggestionValue(_ value: String) -> Text {
        Text(verbatim: value.isEmpty ? "–" : nutrientText(value))
    }

    private var suggestions: [RepositoryFood] {
        let query = RepositoryFood.nameKey(name)
        guard !query.isEmpty else { return [] }
        return ((try? loadRepository()) ?? []).filter { RepositoryFood.nameKey($0.name).contains(query) }
    }

    private func selectFood(_ food: RepositoryFood) {
        selectedFood = food
        name = food.name
        per100g = food.per100g
        cal = food.rates.calories
        protein = food.rates.protein
        fats = food.rates.fats
        carbs = food.rates.carbs
        fiber = food.rates.fiberText
        selectedScreen = .logs
        focusedInput = .weight
    }

    private typealias NutrientField = KeyPath<NutrientRates, String>
    @State private var repositorySearch = ""
    @State private var sortField: NutrientField?
    @State private var descending = true

    private func sortHeader(_ title: LocalizedStringKey, field: NutrientField) -> some View {
        Button {
            if sortField != field {
                sortField = field
                descending = true
            } else if descending {
                descending = false
            } else {
                sortField = nil
            }
        } label: {
            HStack(spacing: 2) {
                Text(title)
                if sortField == field {
                    Image(systemName: descending ? "arrow.down" : "arrow.up")
                        .accessibilityHidden(true)
                }
            }
            .lineLimit(1)
            .minimumScaleFactor(0.75)
            .frame(maxWidth: .infinity, minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityValue(sortField == field ? (descending ? Text("Descending") : Text("Ascending")) : Text(""))
        .accessibilityHint("Tap to cycle through descending, ascending, and alphabetical order.")
    }

    private func sortedFoods(_ foods: [RepositoryFood]) -> [RepositoryFood] {
        let alphabetical = foods.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
        guard let sortField, showsFiber || sortField != \.fiberText else { return alphabetical }

        // Stable sorting preserves alphabetical order for ties and keeps missing values last.
        return alphabetical.map { food in
            (food, Double(normalizedNumber(food.rates[keyPath: sortField])))
        }.sorted { lhs, rhs in
            guard let left = lhs.1 else { return false }
            guard let right = rhs.1 else { return true }
            return descending ? left > right : left < right
        }.map { $0.0 }
    }

    private var repositoryScreen: some View {
        let query = RepositoryFood.nameKey(repositorySearch)
        let foods = sortedFoods(((try? loadRepository()) ?? []).filter { food in
            query.isEmpty || RepositoryFood.nameKey(food.name).contains(query)
        })
        return List {
            Section {
                ForEach(foods) { food in
                    Button {
                        selectFood(food)
                    } label: {
                        VStack(alignment: .leading, spacing: 4) {
                            HStack(alignment: .firstTextBaseline, spacing: 6) {
                                Text(food.name).font(.headline)
                                Text(food.per100g ? "Per 100 g" : "Per portion")
                                    .font(.caption)
                                Spacer(minLength: 0)
                                Text("Added \(food.addedAt, format: .dateTime.year(.twoDigits).month(.twoDigits).day().hour().minute())")
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                                    .multilineTextAlignment(.trailing)
                            }
                            nutrientColumns(Text(verbatim: nutrientText(food.rates.calories)), Text(verbatim: nutrientText(food.rates.protein)),
                                            Text(verbatim: nutrientText(food.rates.fats)), Text(verbatim: nutrientText(food.rates.carbs)),
                                            Text(verbatim: nutrientText(food.rates.fiberText)))
                        }
                    }
                    .buttonStyle(.plain)
                    .swipeActions(edge: .leading, allowsFullSwipe: false) {
                        Button("Edit", systemImage: "pencil") { editingFood = food }
                            .tint(.blue)
                        Button("Duplicate", systemImage: "doc.on.doc") {
                            newFoodDraft = RepositoryFood(name: food.name, rates: food.rates, per100g: food.per100g, components: food.components)
                        }
                        .tint(.indigo)
                    }
                    .swipeActions(edge: .trailing) {
                        Button("Delete", systemImage: "trash", role: .destructive) {
                            deletingFood = food
                        }
                    }
                }
            } header: {
                nutrientColumns(
                    sortHeader("kcal", field: \.calories),
                    sortHeader("Protein (g)", field: \.protein),
                    sortHeader("Fat (g)", field: \.fats),
                    sortHeader("Carbs (g)", field: \.carbs),
                    sortHeader("Fiber (g)", field: \.fiberText)
                )
                .font(.caption)
                .textCase(nil)
            }
        }
        .listStyle(.plain)
        .overlay {
            if foods.isEmpty {
                Text(query.isEmpty ? "Foods you log will appear here." : "No matching foods")
                    .foregroundStyle(.secondary)
            }
        }
        .safeAreaInset(edge: .bottom) {
            HStack(spacing: 8) {
                HStack {
                    Image(systemName: "magnifyingglass")
                        .foregroundStyle(.secondary)
                        .accessibilityHidden(true)
                    TextField("Search by name", text: $repositorySearch)
                        .textFieldStyle(.plain)
                        .autocorrectionDisabled()
                        .submitLabel(.search)
                    if !repositorySearch.isEmpty {
                        Button("Clear search", systemImage: "xmark.circle.fill") {
                            repositorySearch = ""
                        }
                        .labelStyle(.iconOnly)
                        .foregroundStyle(.secondary)
                    }
                }
                .roundedInputField()
                .frame(maxWidth: .infinity)
                Button("New") {
                    newFoodDraft = RepositoryFood(
                        name: "", rates: NutrientRates(calories: "", protein: "", fats: "", carbs: "", fiber: nil),
                        per100g: true
                    )
                }
                    .roundedActionButton()
                    .fixedSize()
            }
            .padding()
        }
        .sheet(item: $newFoodDraft) { draft in
            RepositoryEditor(food: draft, isNew: true, foods: (try? loadRepository()) ?? [], showsFiber: showsFiber,
                             numberField: plainNumberField, validate: validatedFood) { food, _ in
                var foods = try loadRepository()
                let key = foodKey(food)
                guard !foods.contains(where: { foodKey($0) == key }) else { return false }
                var newFood = food
                newFood.addedAt = .now
                foods.append(newFood)
                repositoryData = try JSONEncoder().encode(foods)
                repositorySearch = ""
                return true
            }
        }
        .sheet(item: $editingFood) { food in
            RepositoryEditor(food: food, foods: (try? loadRepository()) ?? [], showsFiber: showsFiber,
                             numberField: plainNumberField, validate: validatedFood, save: saveFood)
        }
        .alert("Delete from Repository?", isPresented: Binding(
            get: { deletingFood != nil },
            set: { if !$0 { deletingFood = nil } }
        ), presenting: deletingFood) { food in
            Button("Delete", role: .destructive) {
                do {
                    let foods = try loadRepository().filter { $0.id != food.id }
                    repositoryData = try JSONEncoder().encode(foods)
                } catch {
                    showSaveError = true
                }
            }
            Button("Cancel", role: .cancel) {}
        } message: { food in
            Text("“\(food.name)” will be removed from Repository and suggestions. Existing logs will stay unchanged.")
        }
        .alert("Couldn’t save changes", isPresented: $showSaveError) {
            Button("OK") {}
        }
    }

    private func validatedFood(_ draft: RepositoryFood) -> RepositoryFood? {
        var food = draft
        food.name = draft.name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !food.name.isEmpty else { return nil }
        if var components = draft.components {
            guard !components.isEmpty else { return nil }
            let fields: [WritableKeyPath<NutrientRates, String>] = [
                \.calories, \.protein, \.fats, \.carbs, \.fiberText
            ]
            var totals = Array<Double?>(repeating: nil, count: fields.count)
            var weight = 0.0
            var hasAllWeights = true
            for index in components.indices {
                var part = components[index]
                part.name = part.name.trimmingCharacters(in: .whitespacesAndNewlines)
                if part.name.isEmpty {
                    part.name = String(localized: "Ingredient \(index + 1)")
                }
                var multiplier = 1.0
                if part.weight.isEmpty && !part.per100g {
                    hasAllWeights = false
                } else {
                    guard let grams = Double(normalizedNumber(part.weight)), grams.isFinite, grams > 0 else { return nil }
                    weight += grams
                    if part.per100g { multiplier = grams / 100 }
                }
                part.rates = roundedRates(part.rates)
                for (offset, field) in fields.enumerated() {
                    let input = part.rates[keyPath: field]
                    if input.isEmpty { continue }
                    guard let value = Double(normalizedNumber(input)), value.isFinite, value >= 0 else { return nil }
                    totals[offset] = (totals[offset] ?? 0) + value * multiplier
                }
                components[index] = part
            }
            // Without a complete weight, only the combined portion can be calculated.
            guard weight.isFinite else { return nil }
            food.components = components
            food.per100g = hasAllWeights
            for (offset, field) in fields.enumerated() {
                if let total = totals[offset] {
                    let value = hasAllWeights ? total / weight * 100 : total
                    guard value.isFinite else { return nil }
                    food.rates[keyPath: field] = formattedNutrient(value)
                } else {
                    food.rates[keyPath: field] = ""
                }
            }
            return food
        }
        let rates = draft.rates
        for value in [rates.calories, rates.protein, rates.fats, rates.carbs, rates.fiberText] where !value.isEmpty {
            guard let number = Double(normalizedNumber(value)), number.isFinite, number >= 0 else { return nil }
        }
        food.rates = roundedRates(rates)
        return food
    }

    private func saveFood(_ food: RepositoryFood, confirmingMerge: Bool) throws -> Bool {
        var foods = try loadRepository()
        guard let index = foods.firstIndex(where: { $0.id == food.id }) else {
            throw CocoaError(.fileNoSuchFile)
        }
        let key = foodKey(food)
        if foods.contains(where: { $0.id != food.id && foodKey($0) == key }) {
            guard confirmingMerge else { return false }
            foods.remove(at: index)
        } else {
            foods[index] = food
        }
        repositoryData = try JSONEncoder().encode(foods)
        return true
    }

    private func entryEditor(_ entry: FoodEntry) -> some View {
        func rate(_ total: String) -> String {
            guard let grams = Double(normalizedNumber(entry.weight)), grams > 0,
                  let amount = Double(normalizedNumber(total)) else { return "" }
            return formattedNutrient(amount / grams * 100)
        }
        let rates = entry.rates ?? NutrientRates(calories: rate(entry.calories), protein: rate(entry.protein),
                                                fats: rate(entry.fats), carbs: rate(entry.carbs), fiber: rate(entry.fiberText))
        return EntryEditor(entry: entry, rates: rates, numberField: plainNumberField, makeEntry: makeEntry) { updated in
            var entries = try loadEntries()
            guard let index = entries.firstIndex(where: { $0.id == entry.id }) else {
                throw CocoaError(.fileNoSuchFile)
            }
            entries[index] = updated
            savedData = try JSONEncoder().encode(entries)
        }
    }

    private func deleteEntries(withIDs ids: Set<UUID>) {
        do {
            var entries = try loadEntries()
            entries.removeAll { ids.contains($0.id) }
            savedData = try JSONEncoder().encode(entries)
        } catch {
            showSaveError = true
        }
    }

    private func nutrientColumns(_ calories: some View, _ protein: some View, _ fat: some View, _ carbs: some View, _ fiber: some View) -> some View {
        HStack(alignment: .top, spacing: 0) {
            calories.frame(maxWidth: .infinity)
            protein.frame(maxWidth: .infinity)
            fat.frame(maxWidth: .infinity)
            carbs.frame(maxWidth: .infinity)
            if showsFiber { fiber.frame(maxWidth: .infinity) }
        }
    }

    private func goalColor(for total: Double, goal: Double) -> Color {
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

    private func nutrientSum(_ entries: [FoodEntry], field: KeyPath<FoodEntry, String>) -> Double {
        entries.reduce(0) { total, entry in
            guard let value = Double(normalizedNumber(entry[keyPath: field])),
                  value.isFinite, value >= 0 else { return total }
            return total + value
        }
    }

    private func calendarDays(containing date: Date) -> [Date] {
        guard let week = calendar.dateInterval(of: .weekOfYear, for: date) else { return [] }
        return (-21...6).compactMap { calendar.date(byAdding: .day, value: $0, to: week.start) }
    }

    private func calendarDay(_ date: Date, entries: [FoodEntry]) -> some View {
        let today = calendar.isDateInToday(date)
        let showGoal = dailyGoalsEnabled && !entries.isEmpty
        let calories = nutrientSum(entries, field: \.calories)
        let goal = goalsForDay(date, entries: entries).calories
        return Button {
            showsHistory = !today
            requestedLogDay = today ? nil : date
            selectedScreen = .logs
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
                        .fill(showGoal ? goalColor(for: calories, goal: goal) : Color.clear)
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

    private var profileCalendar: some View {
        let days = calendarDays(containing: .now)
        let entries = (try? loadEntries()) ?? []
        let groups = Dictionary(grouping: entries) { entry in
            entry.loggedAt.map { calendar.startOfDay(for: $0) }
        }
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

    private func nutrientSummary(_ entries: [FoodEntry], day: Date?) -> some View {
        // Entries written before goal customization used the original daily targets.
        let goals = goalsForDay(day, entries: entries)
        func sum(_ field: KeyPath<FoodEntry, String>) -> Double {
            nutrientSum(entries, field: field)
        }

        func goalTotal(_ field: KeyPath<FoodEntry, String>, goal: Double) -> Text {
            let total = sum(field)
            return Text(total, format: .number.precision(.fractionLength(0...2)))
                .foregroundStyle(!dailyGoalsEnabled || day == nil ? Color.primary : goalColor(for: total, goal: goal))
        }

        return VStack(alignment: .leading, spacing: 4) {
            Group {
                if let day {
                    Text(day, format: .dateTime.year().month(.wide).day())
                        .foregroundStyle(Color.primary)
                } else {
                    Text("Undated entries")
                }
            }
            .font(.headline)
            nutrientColumns(Text("kcal"), Text("Protein (g)"), Text("Fat (g)"), Text("Carbs (g)"), Text("Fiber (g)"))
                .font(.caption)
            nutrientColumns(
                goalTotal(\.calories, goal: goals.calories),
                goalTotal(\.protein, goal: goals.protein),
                goalTotal(\.fats, goal: goals.fats),
                goalTotal(\.carbs, goal: goals.carbs),
                goals.fiber.map { goalTotal(\.fiberText, goal: $0) } ?? Text(sum(\.fiberText), format: .number.precision(.fractionLength(0...2)))
            )
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, 8)
        .padding(.horizontal, 16)
        .background(colorScheme == .dark ? Color(white: 0.17) : Color(white: 0.91))
    }

    var body: some View {
        VStack(spacing: 0) {
            Picker("", selection: $selectedScreen) {
                Text("Logs").tag(Screen.logs)
                Text("Repository").tag(Screen.repository)
                Text("Profile").tag(Screen.profile)
            }
            .pickerStyle(.segmented)
            .padding(.horizontal)
            .padding(.vertical, 8)

            switch selectedScreen {
            case .logs:
                logs
            case .repository:
                repositoryScreen
            case .profile:
                Form {
                    profileCalendar
                    Toggle("Show fiber", isOn: $showsFiber)
                    Toggle("Daily goals", isOn: $dailyGoalsEnabled)
                    if dailyGoalsEnabled {
                        let todayEntries = ((try? loadEntries()) ?? []).filter {
                            $0.loggedAt.map(calendar.isDateInToday) == true
                        }
                        GoalSettings(goals: goalsForDay(.now, entries: todayEntries), locale: locale,
                                     numberField: plainNumberField, save: saveGoalsForToday)
                    }
                }
            }
        }
        .task {
            guard !roundedNutrients || repositoryData.isEmpty || !repositoryIncludesVariants else { return }
            do {
                try migrateNutrients()
            } catch {
                showSaveError = true
            }
        }
    }

    private var logs: some View {
        let entries = (try? loadEntries()) ?? []
        let groups = Dictionary(grouping: entries) { entry in
            entry.loggedAt.map { calendar.startOfDay(for: $0) }
        }
        let today = calendar.startOfDay(for: .now)
        let history = groups.keys.filter { ($0 ?? .distantPast) < today }
            .sorted { ($0 ?? .distantPast) < ($1 ?? .distantPast) }
        let days = (showsHistory ? history : []) + [today]
        let previousEntryID = history.last.flatMap { groups[$0]?.last?.id }
        return ScrollViewReader { proxy in
            List {
                ForEach(days, id: \.self) { day in
                    let entries = groups[day] ?? []
                    let summary = nutrientSummary(entries, day: day)
                        .textCase(nil)
                        .listRowInsets(EdgeInsets())
                    Section {
                        if showsHistory {
                            summary.id(day ?? Date.distantPast)
                        }
                        if entries.isEmpty {
                            Text("No entries today")
                                .foregroundStyle(.secondary)
                        }
                        ForEach(entries) { entry in
                            FoodEntryRow(entry: entry, showsFiber: showsFiber, nutrientText: nutrientText)
                            .swipeActions(edge: .leading, allowsFullSwipe: false) {
                                Button("Edit", systemImage: "pencil") { editingEntry = entry }
                                    .tint(.blue)
                            }
                            .listRowInsets(EdgeInsets(top: 8, leading: 16, bottom: 8, trailing: 16))
                        }
                        .onDelete { offsets in
                            deleteEntries(withIDs: Set(offsets.map { entries[$0].id }))
                        }
                    } header: {
                        if !showsHistory {
                            summary
                        }
                    }
                }
            }
            .scrollBounceBehavior(.always, axes: .vertical)
            .onScrollGeometryChange(for: Bool.self) { geometry in
                geometry.contentOffset.y + geometry.contentInsets.top < -60
            } action: { _, pulledPastThreshold in
                if pulledPastThreshold {
                    showsHistory = true
                }
            }
            .onScrollGeometryChange(for: Bool.self) { geometry in
                let bottomOffset = max(
                    -geometry.contentInsets.top,
                    geometry.contentSize.height + geometry.contentInsets.bottom - geometry.containerSize.height
                )
                return geometry.contentOffset.y > bottomOffset + 60
            } action: { _, pulledPastBottom in
                if pulledPastBottom {
                    showsHistory = false
                }
            }
            .listStyle(.plain)
            .contentMargins(.horizontal, 0, for: .scrollContent)
            .task(id: requestedLogDay) {
                guard let day = requestedLogDay else { return }
                await Task.yield()
                guard !Task.isCancelled else { return }
                proxy.scrollTo(day, anchor: .top)
                requestedLogDay = nil
            }
            .onChange(of: showsHistory) { _, isShowing in
                guard isShowing, let previousEntryID else { return }
                proxy.scrollTo(previousEntryID, anchor: .top)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .safeAreaInset(edge: .bottom) {
            VStack {
                if focusedInput == .name && !suggestions.isEmpty {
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
                HStack(spacing: 8) {
                    TextField("Name", text: $name)
                        .focused($focusedInput, equals: .name)
                        .onChange(of: name) { _, value in
                            if let selectedFood, RepositoryFood.nameKey(value) != RepositoryFood.nameKey(selectedFood.name) {
                                self.selectedFood = nil
                            }
                        }
                        .roundedInputField()
                    numberField("Weight (g)", text: $weight)
                        .focused($focusedInput, equals: .weight)
                        .frame(idealWidth: 85, maxWidth: 100)
                }
                HStack(spacing: 8) {
                    numberField("Calories", text: $cal)
                    numberField("Protein", text: $protein)
                    numberField("Fats", text: $fats)
                    numberField("Carbs", text: $carbs)
                    if showsFiber { numberField("Fiber (g)", text: $fiber) }
                }
                HStack(spacing: 4) {
                    Toggle("per 100g", isOn: $per100g)
                        .toggleStyle(.switch)
                        .font(.caption2)
                        .fixedSize()
                    Spacer(minLength: 0)
                    DatePicker("Entry date", selection: Binding(
                        get: { entryDate ?? calendar.startOfDay(for: .now) },
                        set: { entryDate = $0 }
                    ), in: ...Date.now, displayedComponents: .date)
                    .datePickerStyle(.compact)
                    .labelsHidden()
                    .controlSize(.small)
                    Spacer(minLength: 0)
                    Button("Save Entry", action: saveEntry)
                        .roundedActionButton()
                        .disabled(portionEntry == nil)
                }
            }
            .padding()
        }
        .sheet(item: $editingEntry) { entry in
            entryEditor(entry)
        }
        .alert("Couldn’t save changes", isPresented: $showSaveError) {
            Button("OK") {}
        }
    }
}

private struct FoodEntryRow: View {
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

private struct GoalSettings<Field: View>: View {
    let goals: DailyGoals
    let numberField: (LocalizedStringKey, Binding<String>) -> Field
    let save: (DailyGoals) throws -> Void
    let locale: Locale
    @State private var calories: String
    @State private var protein: String
    @State private var fats: String
    @State private var carbs: String
    @State private var fiber: String
    @State private var saveFailed = false

    init(goals: DailyGoals, locale: Locale, numberField: @escaping (LocalizedStringKey, Binding<String>) -> Field,
         save: @escaping (DailyGoals) throws -> Void) {
        self.goals = goals
        self.locale = locale
        self.numberField = numberField
        self.save = save
        func display(_ value: Double) -> String {
            value.formatted(.number.locale(locale).grouping(.never).precision(.significantDigits(1...17)))
        }
        _calories = State(initialValue: display(goals.calories))
        _protein = State(initialValue: display(goals.protein))
        _fats = State(initialValue: display(goals.fats))
        _carbs = State(initialValue: display(goals.carbs))
        _fiber = State(initialValue: goals.fiber.map(display) ?? "")
    }

    private var draft: DailyGoals {
        func positive(_ input: String) -> Double? {
            let text = input.replacingOccurrences(of: ",", with: ".")
                .replacingOccurrences(of: locale.decimalSeparator ?? ".", with: ".")
                .map { $0.wholeNumberValue.map(String.init) ?? String($0) }.joined()
            guard let value = Double(text), value.isFinite, value > 0 else { return nil }
            return value
        }
        return DailyGoals(calories: positive(calories) ?? goals.calories,
                          protein: positive(protein) ?? goals.protein,
                          fats: positive(fats) ?? goals.fats,
                          carbs: positive(carbs) ?? goals.carbs,
                          fiber: fiber.isEmpty ? nil : (positive(fiber) ?? goals.fiber))
    }

    var body: some View {
        Section {
            goalField("Calories (kcal)", $calories)
            goalField("Protein (g)", $protein)
            goalField("Fat (g)", $fats)
            goalField("Carbs (g)", $carbs)
            goalField("Fiber (g, optional)", $fiber)
        } footer: {
            Text("Goals must be greater than zero. Changes apply to today and future days. Earlier days keep their goals.")
        }
        .onChange(of: draft) { _, updated in
            guard updated != goals else { return }
            do { try save(updated) } catch { saveFailed = true }
        }
        .alert("Couldn’t save goals", isPresented: $saveFailed) {
            Button("OK") {}
        }
    }

    private func goalField(_ title: LocalizedStringKey, _ binding: Binding<String>) -> some View {
        LabeledContent(title) {
            numberField(title, binding)
                .multilineTextAlignment(.trailing)
        }
    }
}


private enum RecipeFocus: Hashable {
    case title
    case name(UUID), weight(UUID), calories(UUID), protein(UUID), fats(UUID), carbs(UUID), fiber(UUID)
}

private extension Binding where Value == [FoodComponent] {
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

private struct ComponentFields<Field: View>: View {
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

private struct RepositoryEditor<Field: View>: View {
    @State private var draft: RepositoryFood
    @State private var isComplex: Bool
    @State private var components: [FoodComponent]
    @FocusState private var recipeFocus: RecipeFocus?

    private func moveFocus(_ key: KeyPress) -> KeyPress.Result {
        guard isComplex, let current = recipeFocus else { return .ignored }
        var order: [RecipeFocus] = [.title]
        for component in components {
            let id = component.id
            order += [.name(id), .weight(id), .calories(id), .protein(id), .fats(id), .carbs(id)]
            if showsFiber { order.append(.fiber(id)) }
        }
        guard let index = order.firstIndex(of: current) else { return .ignored }
        let next = index + (key.modifiers.contains(.shift) ? -1 : 1)
        recipeFocus = order.indices.contains(next) ? order[next] : nil
        return .handled
    }
    let foods: [RepositoryFood]
    let showsFiber: Bool

    private var validatedDraft: RepositoryFood? {
        var candidate = draft
        candidate.components = isComplex ? components : nil
        return validate(candidate)
    }
    private let isNew: Bool
    @State private var showDuplicate = false
    let numberField: (LocalizedStringKey, Binding<String>) -> Field
    let validate: (RepositoryFood) -> RepositoryFood?
    let save: (RepositoryFood, Bool) throws -> Bool
    @Environment(\.dismiss) private var dismiss
    @State private var showMerge = false
    @State private var saveFailed = false

    init(food: RepositoryFood, isNew: Bool = false, foods: [RepositoryFood], showsFiber: Bool,
         numberField: @escaping (LocalizedStringKey, Binding<String>) -> Field,
         validate: @escaping (RepositoryFood) -> RepositoryFood?,
         save: @escaping (RepositoryFood, Bool) throws -> Bool) {
        self.isNew = isNew
        self.foods = foods
        self.showsFiber = showsFiber
        _isComplex = State(initialValue: food.components != nil)
        _components = State(initialValue: food.components ?? [FoodComponent()])
        _draft = State(initialValue: food)
        self.numberField = numberField
        self.validate = validate
        self.save = save
    }

    private func commit(confirmingMerge: Bool = false) {
        guard let food = validatedDraft else { return }
        do {
            if try save(food, confirmingMerge) {
                dismiss()
            } else if isNew {
                showDuplicate = true
            } else {
                showMerge = true
            }
        } catch {
            saveFailed = true
        }
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    LabeledContent("Name") {
                        TextField("Name", text: $draft.name)
                            .focused($recipeFocus, equals: .title)
                            .textFieldStyle(.plain)
                    }
                    Toggle("Complex entry", isOn: $isComplex)
                }
                if isComplex {
                    ForEach(components) { component in
                        Section {
                            ComponentFields(component: $components.ingredient(component), foods: foods, showsFiber: showsFiber,
                                            numberField: numberField,
                                            position: (components.firstIndex { $0.id == component.id } ?? 0) + 1,
                                            focus: $recipeFocus)
                        } header: {
                            if components.count > 1 {
                                HStack {
                                    Spacer()
                                    Button("Remove ingredient", systemImage: "minus.circle", role: .destructive) {
                                        recipeFocus = nil
                                        components.removeAll { $0.id == component.id }
                                    }
                                    .labelStyle(.iconOnly)
                                }
                            }
                        }
                    }
                    Button("Add ingredient", systemImage: "plus") {
                        components.append(FoodComponent())
                    }
                } else {
                    NutritionFields(per100g: $draft.per100g, rates: $draft.rates, numberField: numberField)
                }
            }
            .multilineTextAlignment(.trailing)
            .onKeyPress(.tab, phases: .down, action: moveFocus)
            .navigationTitle(isNew ? "New Repository food" : "Edit Repository food")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { commit() }
                        .roundedActionButton()
                        .disabled(validatedDraft == nil)
                }
            }
            .alert("Food already in Repository", isPresented: $showDuplicate) {
                Button("OK") {}
            } message: {
                Text("A food with this name, serving basis, and nutrient values already exists.")
            }
            .alert("Merge duplicate foods?", isPresented: $showMerge) {
                Button("Merge", role: .destructive) { commit(confirmingMerge: true) }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("A matching food already exists. Merging removes the food you’re editing and keeps the existing food and its Added date. Your logs will stay unchanged.")
            }
            .alert("Couldn’t save changes", isPresented: $saveFailed) {
                Button("OK") {}
            }
        }
    }
}

private struct NutritionFields<Field: View>: View {
    @Binding var per100g: Bool
    @Binding var rates: NutrientRates
    let numberField: (LocalizedStringKey, Binding<String>) -> Field

    private func numericRow(_ title: LocalizedStringKey, _ binding: Binding<String>) -> some View {
        LabeledContent(title) { numberField(title, binding) }
    }

    var body: some View {
        Section(per100g ? "Nutrition per 100 g" : "Nutrition per portion") {
            Toggle("per 100g", isOn: $per100g)
                .toggleStyle(.switch)
            numericRow("Calories (kcal)", $rates.calories)
            numericRow("Protein (g)", $rates.protein)
            numericRow("Fat (g)", $rates.fats)
            numericRow("Carbs (g)", $rates.carbs)
            numericRow("Fiber (g)", $rates.fiberText)
        }
    }
}

private struct EntryEditor<Field: View>: View {
    let entry: FoodEntry
    let initialRates: NutrientRates
    let numberField: (LocalizedStringKey, Binding<String>) -> Field
    let makeEntry: (String, String, Bool, NutrientRates) -> FoodEntry?
    let save: (FoodEntry) throws -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var name: String
    @State private var weight: String
    @State private var per100g: Bool
    @State private var rates: NutrientRates
    @State private var saveFailed = false

    init(entry: FoodEntry, rates: NutrientRates, numberField: @escaping (LocalizedStringKey, Binding<String>) -> Field,
         makeEntry: @escaping (String, String, Bool, NutrientRates) -> FoodEntry?, save: @escaping (FoodEntry) throws -> Void) {
        self.entry = entry
        self.initialRates = rates
        self.numberField = numberField
        self.makeEntry = makeEntry
        self.save = save
        _name = State(initialValue: entry.name)
        _weight = State(initialValue: entry.weight)
        _per100g = State(initialValue: entry.per100g ?? true)
        _rates = State(initialValue: rates)
    }

    private var updatedEntry: FoodEntry? {
        guard var updated = makeEntry(name, weight, per100g, rates) else { return nil }
        updated.id = entry.id
        updated.loggedAt = entry.loggedAt
        updated.goals = entry.goals
        if weight == entry.weight && per100g == (entry.per100g ?? true) {
            if rates.calories == initialRates.calories { updated.calories = entry.calories }
            if rates.protein == initialRates.protein { updated.protein = entry.protein }
            if rates.fats == initialRates.fats { updated.fats = entry.fats }
            if rates.carbs == initialRates.carbs { updated.carbs = entry.carbs }
            if rates.fiberText == initialRates.fiberText { updated.fiber = entry.fiber }
        }
        return updated
    }

    private func numericRow(_ title: LocalizedStringKey, _ binding: Binding<String>) -> some View {
        LabeledContent(title) { numberField(title, binding) }
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    LabeledContent("Name") {
                        TextField("Name", text: $name)
                            .textFieldStyle(.plain)
                    }
                    numericRow("Weight (g)", $weight)
                }
                NutritionFields(per100g: $per100g, rates: $rates, numberField: numberField)
            }
            .multilineTextAlignment(.trailing)
            .navigationTitle("Edit entry")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button {
                        dismiss()
                    } label: {
                        Text("Cancel")
                            .fixedSize(horizontal: true, vertical: false)
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        guard let updatedEntry else { return }
                        do {
                            try save(updatedEntry)
                            dismiss()
                        } catch {
                            saveFailed = true
                        }
                    }
                    .roundedActionButton()
                    .disabled(updatedEntry == nil)
                }
            }
            .alert("Couldn’t save changes", isPresented: $saveFailed) {
                Button("OK") {}
            }
        }
    }
}

#Preview {
    ContentView()
}

#Playground {
    _ = 1 + 2
}


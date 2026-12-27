import SwiftUI

struct RepositoryView: View {
    @Bindable var model: RepositoryViewModel
    let selectFood: (RepositoryFood) -> Void
    private var storage = StorageService()
    @State private var editingFood: RepositoryFood?
    @State private var newFoodDraft: RepositoryFood?
    @State private var deletingFood: RepositoryFood?
    @AppStorage("showsFiber") private var showsFiber = false
    @State private var showSaveError = false

    private func sortHeader(_ title: LocalizedStringKey, field: RepositoryViewModel.NutrientField) -> some View {
        Button {
            model.cycleSort(field)
        } label: {
            HStack(spacing: 2) {
                Text(title)
                if model.sortField == field {
                    Image(systemName: model.descending ? "arrow.down" : "arrow.up")
                        .accessibilityHidden(true)
                }
            }
            .lineLimit(1)
            .minimumScaleFactor(0.75)
            .frame(maxWidth: .infinity, minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityValue(model.sortField == field ? (model.descending ? Text("Descending") : Text("Ascending")) : Text(""))
        .accessibilityHint("Tap to cycle through descending, ascending, and alphabetical order.")
    }

    var body: some View {
        let query = RepositoryFood.nameKey(model.repositorySearch)
        let foods = model.sortedFoods(((try? storage.loadRepository()) ?? []).filter { food in
            query.isEmpty || RepositoryFood.nameKey(food.name).contains(query)
        }, showsFiber: showsFiber, calculator: storage.calculator)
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
                            nutrientColumns(showsFiber, Text(verbatim: storage.calculator.nutrientText(food.rates.calories)), Text(verbatim: storage.calculator.nutrientText(food.rates.protein)),
                                            Text(verbatim: storage.calculator.nutrientText(food.rates.fats)), Text(verbatim: storage.calculator.nutrientText(food.rates.carbs)),
                                            Text(verbatim: storage.calculator.nutrientText(food.rates.fiberText)))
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
                nutrientColumns(showsFiber,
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
                    TextField("Search by name", text: $model.repositorySearch)
                        .textFieldStyle(.plain)
                        .autocorrectionDisabled()
                        .submitLabel(.search)
                    if !model.repositorySearch.isEmpty {
                        Button("Clear search", systemImage: "xmark.circle.fill") {
                            model.repositorySearch = ""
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
            RepositoryEditor(food: draft, isNew: true, foods: (try? storage.loadRepository()) ?? [], showsFiber: showsFiber,
                             numberField: plainNumberField, validate: storage.calculator.validatedFood) { food, _ in
                guard try storage.insertFood(food) else { return false }
                model.repositorySearch = ""
                return true
            }
        }
        .sheet(item: $editingFood) { food in
            RepositoryEditor(food: food, foods: (try? storage.loadRepository()) ?? [], showsFiber: showsFiber,
                             numberField: plainNumberField, validate: storage.calculator.validatedFood, save: storage.saveFood)
        }
        .alert("Delete from Repository?", isPresented: Binding(
            get: { deletingFood != nil },
            set: { if !$0 { deletingFood = nil } }
        ), presenting: deletingFood) { food in
            Button("Delete", role: .destructive) {
                do {
                    try storage.deleteFood(food)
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
}

import SwiftUI

struct RepositoryEditor<Field: View>: View {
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

import SwiftUI

struct ContentView: View {
    private enum Screen {
        case logs, repository, profile
    }
    @State private var selectedScreen: Screen = .logs
    @State private var showSaveError = false
    @State private var logs = LogsViewModel()
    @State private var repository = RepositoryViewModel()
    private var storage = StorageService()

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
                LogsView(model: logs)
            case .repository:
                RepositoryView(model: repository) { food in
                    logs.selectFood(food)
                    selectedScreen = .logs
                }
            case .profile:
                ProfileView { day, today in
                    logs.showsHistory = !today
                    logs.requestedLogDay = today ? nil : day
                    selectedScreen = .logs
                }
            }
        }
        .task {
            guard storage.needsMigration else { return }
            do {
                try storage.migrateNutrients()
            } catch {
                showSaveError = true
            }
        }
        .alert("Couldn’t save changes", isPresented: $showSaveError) {
            Button("OK") {}
        }
    }
}

#Preview {
    ContentView()
}

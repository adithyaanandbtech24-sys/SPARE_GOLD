import SwiftUI

@main
struct SpareGoldApp: App {
    @State private var container: AppContainer
    @State private var viewModel: AppViewModel

    init() {
        let initializedContainer = AppContainer()
        _container = State(initialValue: initializedContainer)
        _viewModel = State(initialValue: AppViewModel(container: initializedContainer))
    }

    var body: some Scene {
        WindowGroup {
            OnboardingCoordinatorView(vm: viewModel)
                .preferredColorScheme(.light)
                .tint(SGColor.primary)
        }
    }
}

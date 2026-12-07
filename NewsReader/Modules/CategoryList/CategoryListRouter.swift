import SwiftUI

struct CategoryListRouter: CategoryListRouting {
    let navigator: Navigator

    func showSources(for category: NewsCategory) {
        navigator.push(.sources(category))
    }
}

/// Assembles the module: wires View ⇄ Presenter ⇄ Interactor / Router.
enum CategoryListModule {
    @MainActor
    static func build(container: AppContainer) -> some View {
        let presenter = CategoryListPresenter(
            interactor: CategoryListInteractor(),
            router: CategoryListRouter(navigator: container.navigator)
        )
        return CategoryListView(presenter: presenter)
    }
}

import Foundation
import Observation

@MainActor
@Observable
final class CategoryListPresenter: CategoryListPresenting {
    private(set) var categories: [CategoryViewModel] = []

    @ObservationIgnored private let interactor: any CategoryListInteracting
    @ObservationIgnored private let router: any CategoryListRouting

    init(interactor: any CategoryListInteracting, router: any CategoryListRouting) {
        self.interactor = interactor
        self.router = router
    }

    func onAppear() {
        guard categories.isEmpty else { return }
        categories = interactor.fetchCategories().map(CategoryViewModel.init)
    }

    func didSelect(_ category: CategoryViewModel) {
        router.showSources(for: category.category)
    }
}

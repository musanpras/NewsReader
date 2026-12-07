import SwiftUI

struct SourceListRouter: SourceListRouting {
    let navigator: Navigator

    func showArticles(for source: NewsSource) {
        navigator.push(.articles(source))
    }
}

enum SourceListModule {
    @MainActor
    static func build(category: NewsCategory, container: AppContainer) -> some View {
        let presenter = SourceListPresenter(
            category: category,
            interactor: SourceListInteractor(client: container.httpClient, category: category),
            router: SourceListRouter(navigator: container.navigator)
        )
        return SourceListView(presenter: presenter)
    }
}

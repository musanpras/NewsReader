import SwiftUI

struct ArticleListRouter: ArticleListRouting {
    let navigator: Navigator

    func showArticle(_ article: ArticleViewModel) {
        navigator.push(.articleDetail(article))
    }
}

enum ArticleListModule {
    @MainActor
    static func build(source: NewsSource, container: AppContainer) -> some View {
        let presenter = ArticleListPresenter(
            source: source,
            interactor: ArticleListInteractor(client: container.httpClient),
            router: ArticleListRouter(navigator: container.navigator)
        )
        return ArticleListView(presenter: presenter)
    }
}

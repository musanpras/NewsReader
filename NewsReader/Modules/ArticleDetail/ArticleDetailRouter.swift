import SwiftUI

struct ArticleDetailRouter: ArticleDetailRouting {
    let urlOpener: any URLOpening

    func openExternally(_ url: URL) {
        urlOpener.open(url)
    }
}

enum ArticleDetailModule {
    @MainActor
    static func build(article: ArticleViewModel, container: AppContainer) -> some View {
        let presenter = ArticleDetailPresenter(
            article: article,
            interactor: ArticleDetailInteractor(),
            router: ArticleDetailRouter(urlOpener: container.urlOpener)
        )
        return ArticleDetailView(presenter: presenter)
    }
}

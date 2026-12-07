import Foundation
import Observation

@MainActor
@Observable
final class ArticleDetailPresenter: ArticleDetailPresenting {
    let article: ArticleViewModel
    let url: URL
    private(set) var state: WebPageState = .loading(progress: 0)
    private(set) var reloadToken = 0

    @ObservationIgnored private let interactor: any ArticleDetailInteracting
    @ObservationIgnored private let router: any ArticleDetailRouting

    init(article: ArticleViewModel, interactor: any ArticleDetailInteracting, router: any ArticleDetailRouting) {
        self.article = article
        self.interactor = interactor
        self.router = router
        url = interactor.loadableURL(for: article)
    }

    func webViewDidStartLoading() {
        state = .loading(progress: 0)
    }

    func webViewDidUpdateProgress(_ progress: Double) {
        guard case .loading = state else { return }
        state = .loading(progress: min(max(progress, 0), 1))
    }

    func webViewDidFinishLoading() {
        state = .loaded
    }

    func webViewDidFail(_ error: any Error) {
        guard let apiError = interactor.classify(error) else { return }
        state = .failed(apiError)
    }

    func retry() {
        state = .loading(progress: 0)
        reloadToken += 1
    }

    func didTapOpenInBrowser() {
        router.openExternally(article.url)
    }

    func didRequestExternalURL(_ url: URL) {
        router.openExternally(url)
    }
}

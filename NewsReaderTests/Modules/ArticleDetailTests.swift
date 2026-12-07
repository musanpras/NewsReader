import Foundation
import Testing
import WebKit
@testable import NewsReader

@MainActor
private final class ArticleDetailRouterSpy: ArticleDetailRouting {
    private(set) var opened: [URL] = []

    func openExternally(_ url: URL) {
        opened.append(url)
    }
}

struct ArticleDetailInteractorTests {
    @Test func upgradesInsecureArticleURLs() throws {
        let article = try #require(ArticleViewModel(article: Fixtures.article(title: "t", url: "http://example.com/a?b=1"), fallbackSourceName: "x"))

        #expect(ArticleDetailInteractor().loadableURL(for: article).absoluteString == "https://example.com/a?b=1")
    }

    @Test func ignoresBenignWebViewErrors() {
        let interactor = ArticleDetailInteractor()

        #expect(interactor.classify(URLError(.cancelled)) == nil)
        #expect(interactor.classify(NSError(domain: WKError.errorDomain, code: 102)) == nil)
        #expect(interactor.classify(URLError(.notConnectedToInternet)) == .offline)
        #expect(interactor.classify(URLError(.cannotFindHost)) == .cannotReachServer)
    }
}

@MainActor
struct ArticleDetailPresenterTests {
    private func makePresenter(router: ArticleDetailRouterSpy = ArticleDetailRouterSpy()) throws -> ArticleDetailPresenter {
        let article = try #require(ArticleViewModel(article: Fixtures.article(title: "Story", url: "http://example.com/story"), fallbackSourceName: "x"))
        return ArticleDetailPresenter(article: article, interactor: ArticleDetailInteractor(), router: router)
    }

    @Test func tracksLoadingLifecycle() throws {
        let presenter = try makePresenter()
        #expect(presenter.url.scheme == "https")
        #expect(presenter.state == .loading(progress: 0))

        presenter.webViewDidStartLoading()
        presenter.webViewDidUpdateProgress(0.4)
        #expect(presenter.state == .loading(progress: 0.4))

        presenter.webViewDidUpdateProgress(1.7)
        #expect(presenter.state == .loading(progress: 1))

        presenter.webViewDidFinishLoading()
        #expect(presenter.state == .loaded)

        // Late progress callbacks don't reopen the loading state.
        presenter.webViewDidUpdateProgress(1)
        #expect(presenter.state == .loaded)
    }

    @Test func failureShowsErrorAndRetryReloads() throws {
        let presenter = try makePresenter()

        presenter.webViewDidFail(URLError(.notConnectedToInternet))
        #expect(presenter.state == .failed(.offline))

        let token = presenter.reloadToken
        presenter.retry()
        #expect(presenter.reloadToken == token + 1)
        #expect(presenter.state == .loading(progress: 0))
    }

    @Test func cancelledNavigationIsNotAnError() throws {
        let presenter = try makePresenter()
        presenter.webViewDidStartLoading()

        presenter.webViewDidFail(URLError(.cancelled))

        #expect(presenter.state == .loading(progress: 0))
    }

    @Test func opensOriginalArticleAndExternalLinks() throws {
        let router = ArticleDetailRouterSpy()
        let presenter = try makePresenter(router: router)
        let mail = URL(string: "mailto:news@example.com")!

        presenter.didTapOpenInBrowser()
        presenter.didRequestExternalURL(mail)

        #expect(router.opened.map(\.absoluteString) == ["http://example.com/story", "mailto:news@example.com"])
    }
}

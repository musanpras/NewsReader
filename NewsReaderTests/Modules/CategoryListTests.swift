import Foundation
import Testing
@testable import NewsReader

@MainActor
private final class CategoryListRouterSpy: CategoryListRouting {
    private(set) var shown: [NewsCategory] = []

    func showSources(for category: NewsCategory) {
        shown.append(category)
    }
}

@MainActor
struct CategoryListPresenterTests {
    @Test func listsEveryNewsAPICategory() {
        let presenter = CategoryListPresenter(interactor: CategoryListInteractor(), router: CategoryListRouterSpy())

        presenter.onAppear()

        #expect(presenter.categories.map(\.category) == [.business, .entertainment, .general, .health, .science, .sports, .technology])
        #expect(presenter.categories.allSatisfy { !$0.title.isEmpty && !$0.systemImage.isEmpty })
    }

    @Test func selectingCategoryRoutesToSources() {
        let router = CategoryListRouterSpy()
        let presenter = CategoryListPresenter(interactor: CategoryListInteractor(), router: router)
        presenter.onAppear()

        presenter.didSelect(presenter.categories[2])

        #expect(router.shown == [.general])
    }
}

@MainActor
struct NavigationRouterTests {
    @Test func routersPushExpectedRoutes() throws {
        let navigator = Navigator()
        let article = try #require(ArticleViewModel(article: Fixtures.article(title: "Hello"), fallbackSourceName: "BBC"))

        CategoryListRouter(navigator: navigator).showSources(for: .science)
        SourceListRouter(navigator: navigator).showArticles(for: Fixtures.bbc)
        ArticleListRouter(navigator: navigator).showArticle(article)

        #expect(navigator.path == [.sources(.science), .articles(Fixtures.bbc), .articleDetail(article)])

        navigator.pop()
        #expect(navigator.path.count == 2)
    }

    @Test func detailRouterOpensURLsExternally() {
        let opener = URLOpenerSpy()
        let url = URL(string: "https://example.com")!

        ArticleDetailRouter(urlOpener: opener).openExternally(url)

        #expect(opener.openedURLs == [url])
    }
}

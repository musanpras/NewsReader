import Foundation
import Testing
@testable import NewsReader

private struct ArticleListInteractorStub: ArticleListInteracting {
    let result: @Sendable (_ sourceID: String, _ query: String, _ page: Int) async throws -> Page<Article>

    func fetchArticles(sourceID: String, query: String, page: Int) async throws -> Page<Article> {
        try await result(sourceID, query, page)
    }
}

@MainActor
private final class ArticleListRouterSpy: ArticleListRouting {
    private(set) var shown: [ArticleViewModel] = []

    func showArticle(_ article: ArticleViewModel) {
        shown.append(article)
    }
}

struct ArticleListInteractorTests {
    @Test func requestsEverythingForSourceAndComputesHasMore() async throws {
        let client = StubHTTPClient(json: Fixtures.articlesJSON(totalResults: 45, titles: ["A", "B"]))
        let interactor = ArticleListInteractor(client: client, pageSize: 20)

        let page = try await interactor.fetchArticles(sourceID: "bbc-news", query: "  climate  ", page: 2)

        #expect(page.items.count == 2)
        #expect(page.hasMore) // 2 * 20 < 45
        let endpoint = try #require(client.endpoints.first)
        #expect(endpoint.queryValue(for: "sources") == "bbc-news")
        #expect(endpoint.queryValue(for: "q") == "climate")
        #expect(endpoint.queryValue(for: "page") == "2")
    }

    @Test func lastPageHasNoMore() async throws {
        let client = StubHTTPClient(json: Fixtures.articlesJSON(totalResults: 40, titles: ["A"]))

        let page = try await ArticleListInteractor(client: client, pageSize: 20).fetchArticles(sourceID: "x", query: "", page: 2)

        #expect(!page.hasMore)
    }

    @Test func planResultLimitEndsPaginationGracefully() async throws {
        let client = StubHTTPClient(error: .resultLimitReached)

        let page = try await ArticleListInteractor(client: client).fetchArticles(sourceID: "x", query: "", page: 6)

        #expect(page == Page(items: [], hasMore: false))
    }

    @Test func otherErrorsPropagate() async {
        await #expect(throws: APIError.rateLimited) {
            try await ArticleListInteractor(client: StubHTTPClient(error: .rateLimited)).fetchArticles(sourceID: "x", query: "", page: 2)
        }
        await #expect(throws: APIError.resultLimitReached) {
            try await ArticleListInteractor(client: StubHTTPClient(error: .resultLimitReached)).fetchArticles(sourceID: "x", query: "", page: 1)
        }
    }
}

struct ArticleListFeedFallbackTests {
    /// Stub where `/everything` has nothing for the source but `/top-headlines` does,
    /// which is what NewsAPI really returns for e.g. Ars Technica.
    private func makeClient(everythingTotal: Int) -> StubHTTPClient {
        StubHTTPClient { endpoint in
            switch endpoint.path {
            case "/everything":
                Data(Fixtures.articlesJSON(totalResults: everythingTotal, titles: everythingTotal == 0 ? [] : ["Archive"]).utf8)
            default:
                Data(Fixtures.articlesJSON(totalResults: 25, titles: ["Headline 1", "Headline 2"]).utf8)
            }
        }
    }

    @Test func fallsBackToTopHeadlinesAndRemembersItForNextPages() async throws {
        let client = makeClient(everythingTotal: 0)
        let interactor = ArticleListInteractor(client: client, pageSize: 20)

        let first = try await interactor.fetchArticles(sourceID: "ars-technica", query: "", page: 1)
        let second = try await interactor.fetchArticles(sourceID: "ars-technica", query: "", page: 2)

        #expect(first.items.map(\.title) == ["Headline 1", "Headline 2"])
        #expect(first.hasMore) // 20 < 25
        #expect(!second.hasMore) // 40 >= 25
        #expect(client.endpoints.map(\.path) == ["/everything", "/top-headlines", "/top-headlines"])
        #expect(client.endpoints[1].queryValue(for: "sources") == "ars-technica")
    }

    @Test func keepsEverythingFeedWhenItHasResults() async throws {
        let client = makeClient(everythingTotal: 50)
        let interactor = ArticleListInteractor(client: client, pageSize: 20)

        _ = try await interactor.fetchArticles(sourceID: "techcrunch", query: "", page: 1)
        _ = try await interactor.fetchArticles(sourceID: "techcrunch", query: "", page: 2)

        #expect(client.endpoints.map(\.path) == ["/everything", "/everything"])
    }

    @Test func fallbackDecisionIsPerQuery() async throws {
        let client = StubHTTPClient { endpoint in
            let query = endpoint.queryValue(for: "q")
            let total = (endpoint.path == "/everything" && query == nil) ? 0 : 30
            return Data(Fixtures.articlesJSON(totalResults: total, titles: total == 0 ? [] : ["x"]).utf8)
        }
        let interactor = ArticleListInteractor(client: client, pageSize: 20)

        _ = try await interactor.fetchArticles(sourceID: "s", query: "", page: 1)
        _ = try await interactor.fetchArticles(sourceID: "s", query: "ai", page: 1)
        _ = try await interactor.fetchArticles(sourceID: "s", query: "ai", page: 2)

        #expect(client.endpoints.map(\.path) == ["/everything", "/top-headlines", "/everything", "/everything"])
    }
}

struct ArticleViewModelTests {
    @Test func rejectsUndisplayableArticles() {
        #expect(ArticleViewModel(article: Fixtures.article(title: "[Removed]"), fallbackSourceName: "x") == nil)
        #expect(ArticleViewModel(article: Fixtures.article(title: "  "), fallbackSourceName: "x") == nil)
        #expect(ArticleViewModel(article: Fixtures.article(title: nil), fallbackSourceName: "x") == nil)
        #expect(ArticleViewModel(article: Fixtures.article(title: "Ok", url: nil), fallbackSourceName: "x") == nil)
        #expect(ArticleViewModel(article: Fixtures.article(title: "Ok", url: "ftp://example.com/file"), fallbackSourceName: "x") == nil)
    }

    @Test func cleansUpFields() throws {
        let viewModel = try #require(ArticleViewModel(
            article: Fixtures.article(title: " Headline ", author: "https://facebook.com/someone", image: "http://cdn.example.com/a.jpg", sourceName: nil),
            fallbackSourceName: "Fallback"
        ))

        #expect(viewModel.title == "Headline")
        #expect(viewModel.author == nil)
        #expect(viewModel.sourceName == "Fallback")
        #expect(viewModel.imageURL?.absoluteString == "https://cdn.example.com/a.jpg")
        #expect(viewModel.publishedText != nil)
    }
}

@MainActor
struct ArticleListPresenterTests {
    private func makePresenter(
        router: ArticleListRouterSpy = ArticleListRouterSpy(),
        result: @escaping @Sendable (String, String, Int) async throws -> Page<Article>
    ) -> ArticleListPresenter {
        ArticleListPresenter(source: Fixtures.bbc, interactor: ArticleListInteractorStub(result: result), router: router, searchDebounce: .zero)
    }

    @Test func loadsArticlesAndDropsRemovedOnes() async {
        let presenter = makePresenter { sourceID, _, _ in
            #expect(sourceID == "bbc-news")
            return Page(items: [
                Fixtures.article(title: "One", url: "https://e.com/1"),
                Fixtures.article(title: "[Removed]", url: "https://e.com/2"),
                Fixtures.article(title: "Three", url: "https://e.com/3"),
            ], hasMore: false)
        }

        await presenter.onAppear()

        #expect(presenter.title == "BBC News")
        #expect(presenter.articles.map(\.title) == ["One", "Three"])
    }

    @Test func paginatesWithEndlessScrolling() async {
        let presenter = makePresenter { _, _, page in
            let titles = (1...10).map { "P\(page)-\($0)" }
            return Page(items: titles.map { Fixtures.article(title: $0, url: "https://e.com/\($0)") }, hasMore: page < 3)
        }

        await presenter.onAppear()
        presenter.didDisplay(presenter.articles.last!)
        await waitUntil { presenter.articles.count == 20 && presenter.phase == .loaded }
        presenter.didDisplay(presenter.articles.last!)
        await waitUntil { presenter.articles.count == 30 && presenter.phase == .loaded }

        #expect(presenter.articles.count == 30)
        presenter.didDisplay(presenter.articles.last!)
        #expect(presenter.phase == .loaded) // no page 4
    }

    @Test func searchSendsQueryToInteractor() async {
        let queries = Locked<[String]>([])
        let presenter = makePresenter { _, query, _ in
            queries.withValue { $0.append(query) }
            return Page(items: [Fixtures.article(title: "Result for \(query)", url: "https://e.com/\(query.count)")], hasMore: false)
        }
        await presenter.onAppear()

        presenter.searchText = "  space   x "
        await presenter.pendingSearch?.value

        #expect(queries.current == ["", "space x"])
        #expect(presenter.activeQuery == "space x")
        #expect(presenter.articles.map(\.title) == ["Result for space x"])
    }

    @Test func searchWithoutResultsShowsEmptyState() async {
        let presenter = makePresenter { _, query, _ in
            query.isEmpty ? Page(items: [Fixtures.article(title: "A")], hasMore: false) : Page(items: [], hasMore: false)
        }
        await presenter.onAppear()

        await presenter.search(for: "nothing")

        #expect(presenter.articles.isEmpty)
        #expect(presenter.phase == .loaded)
    }

    @Test func errorIsSurfacedAndRetryRecovers() async {
        let shouldFail = Locked(true)
        let presenter = makePresenter { _, _, _ in
            if shouldFail.current { throw APIError.offline }
            return Page(items: [Fixtures.article(title: "Back online")], hasMore: false)
        }

        await presenter.onAppear()
        #expect(presenter.phase == .failed(.offline))

        shouldFail.withValue { $0 = false }
        await presenter.retry()
        #expect(presenter.articles.map(\.title) == ["Back online"])
    }

    @Test func selectingArticleRoutesToDetail() async {
        let router = ArticleListRouterSpy()
        let presenter = makePresenter(router: router) { _, _, _ in Page(items: [Fixtures.article(title: "Tap me")], hasMore: false) }
        await presenter.onAppear()

        presenter.didSelect(presenter.articles[0])

        #expect(router.shown.map(\.title) == ["Tap me"])
    }
}

import Foundation
import Testing
@testable import NewsReader

private struct SourceListInteractorStub: SourceListInteracting {
    let sources: @Sendable () throws -> [NewsSource]
    let invalidations = Locked(0)

    func fetchSources(matching query: String, page: Int, pageSize: Int) async throws -> Page<NewsSource> {
        SourceListInteractor.page(SourceListInteractor.filter(try sources(), matching: query), page: page, pageSize: pageSize)
    }

    func invalidateCache() async {
        invalidations.withValue { $0 += 1 }
    }
}

@MainActor
private final class SourceListRouterSpy: SourceListRouting {
    private(set) var shown: [NewsSource] = []

    func showArticles(for source: NewsSource) {
        shown.append(source)
    }
}

struct SourceListInteractorTests {
    @Test func fetchesOnceThenPagesLocally() async throws {
        let client = StubHTTPClient(json: Fixtures.sampleSources)
        let interactor = SourceListInteractor(client: client, category: .general)

        let first = try await interactor.fetchSources(matching: "", page: 1, pageSize: 3)
        let second = try await interactor.fetchSources(matching: "", page: 2, pageSize: 3)

        // Sorted by name.
        #expect(first.items.map(\.name) == ["ABC News", "BBC News", "CNN"])
        #expect(first.hasMore)
        #expect(second.items.map(\.name) == ["Le Monde"])
        #expect(!second.hasMore)
        #expect(client.endpoints == [NewsEndpoint.sources(category: .general)])
    }

    @Test func invalidatingCacheRefetches() async throws {
        let client = StubHTTPClient(json: Fixtures.sampleSources)
        let interactor = SourceListInteractor(client: client, category: .business)

        _ = try await interactor.fetchSources(matching: "", page: 1, pageSize: 10)
        await interactor.invalidateCache()
        _ = try await interactor.fetchSources(matching: "", page: 1, pageSize: 10)

        #expect(client.endpoints.count == 2)
    }

    @Test func errorsArePropagatedAndNotCached() async throws {
        let shouldFail = Locked(true)
        let client = StubHTTPClient { _ in
            if shouldFail.current { throw APIError.offline }
            return Data(Fixtures.sampleSources.utf8)
        }
        let interactor = SourceListInteractor(client: client, category: .health)

        await #expect(throws: APIError.offline) {
            try await interactor.fetchSources(matching: "", page: 1, pageSize: 10)
        }
        shouldFail.withValue { $0 = false }
        let page = try await interactor.fetchSources(matching: "", page: 1, pageSize: 10)
        #expect(page.items.count == 4)
    }

    @Test func filterMatchesNameAndDescriptionIgnoringCaseAndDiacritics() {
        let sources = [
            Fixtures.source("a", name: "Le Monde", description: "Actualités"),
            Fixtures.source("b", name: "BBC News", description: "World news"),
            Fixtures.source("c", name: "Wired", description: nil),
        ]

        #expect(SourceListInteractor.filter(sources, matching: "bbc").map(\.id) == ["b"])
        #expect(SourceListInteractor.filter(sources, matching: "ACTUALITES").map(\.id) == ["a"])
        #expect(SourceListInteractor.filter(sources, matching: "  news ").map(\.id) == ["b"])
        #expect(SourceListInteractor.filter(sources, matching: "").count == 3)
        #expect(SourceListInteractor.filter(sources, matching: "zzz").isEmpty)
    }

    @Test func pagingHandlesBoundaries() {
        let sources = (1...5).map { Fixtures.source("\($0)", name: "S\($0)") }

        #expect(SourceListInteractor.page(sources, page: 1, pageSize: 5) == Page(items: sources, hasMore: false))
        #expect(SourceListInteractor.page(sources, page: 2, pageSize: 2).items.map(\.id) == ["3", "4"])
        #expect(SourceListInteractor.page(sources, page: 4, pageSize: 2) == Page(items: [], hasMore: false))
        #expect(SourceListInteractor.page([], page: 1, pageSize: 2) == Page(items: [], hasMore: false))
    }
}

@MainActor
struct SourceListPresenterTests {
    nonisolated private static let manySources = (1...40).map { Fixtures.source(String(format: "s%02d", $0), name: String(format: "Source %02d", $0)) }

    private func makePresenter(
        sources: @escaping @Sendable () throws -> [NewsSource] = { manySources },
        router: SourceListRouterSpy = SourceListRouterSpy()
    ) -> (SourceListPresenter, SourceListInteractorStub) {
        let interactor = SourceListInteractorStub(sources: sources)
        let presenter = SourceListPresenter(category: .technology, interactor: interactor, router: router, searchDebounce: .zero)
        return (presenter, interactor)
    }

    @Test func loadsFirstPageAndPaginates() async {
        let (presenter, _) = makePresenter()

        await presenter.onAppear()
        #expect(presenter.title == "Technology")
        #expect(presenter.sources.count == SourceListPresenter.pageSize)

        presenter.didDisplay(presenter.sources.last!)
        await waitUntil { presenter.sources.count == 2 * SourceListPresenter.pageSize }

        #expect(presenter.sources.count == 2 * SourceListPresenter.pageSize)
    }

    @Test func searchFiltersSourcesAndClearingRestoresThem() async {
        let (presenter, _) = makePresenter()
        await presenter.onAppear()

        presenter.searchText = "source 07"
        await presenter.pendingSearch?.value
        #expect(presenter.activeQuery == "source 07")
        #expect(presenter.sources.map(\.id) == ["s07"])

        presenter.searchText = ""
        await presenter.pendingSearch?.value
        #expect(presenter.activeQuery.isEmpty)
        #expect(presenter.sources.count == SourceListPresenter.pageSize)
    }

    @Test func searchWithNoMatchesShowsEmptyResults() async {
        let (presenter, _) = makePresenter()
        await presenter.onAppear()

        await presenter.search(for: "nothing matches")

        #expect(presenter.sources.isEmpty)
        #expect(presenter.phase == .loaded)
        #expect(presenter.activeQuery == "nothing matches")
    }

    @Test func rapidTypingOnlyAppliesLastQuery() async {
        let interactor = SourceListInteractorStub { Self.manySources }
        let presenter = SourceListPresenter(category: .technology, interactor: interactor, router: SourceListRouterSpy(), searchDebounce: .milliseconds(50))
        await presenter.onAppear()

        presenter.searchText = "s"
        presenter.searchText = "so"
        presenter.searchText = "source 12"
        await presenter.pendingSearch?.value

        #expect(presenter.activeQuery == "source 12")
        #expect(presenter.sources.map(\.id) == ["s12"])
    }

    @Test func refreshInvalidatesCache() async {
        let (presenter, interactor) = makePresenter()
        await presenter.onAppear()

        await presenter.refresh()

        #expect(interactor.invalidations.current == 1)
    }

    @Test func errorIsSurfaced() async {
        let (presenter, _) = makePresenter(sources: { throw APIError.unauthorized(message: "bad key") })

        await presenter.onAppear()

        #expect(presenter.phase == .failed(.unauthorized(message: "bad key")))
    }

    @Test func selectingSourceRoutesToArticles() async {
        let router = SourceListRouterSpy()
        let (presenter, _) = makePresenter(router: router)
        await presenter.onAppear()

        presenter.didSelect(presenter.sources[0])

        #expect(router.shown.map(\.id) == ["s01"])
    }

    @Test func viewModelBuildsMetadata() {
        let viewModel = SourceViewModel(source: Fixtures.bbc, locale: Locale(identifier: "en_US"))

        #expect(viewModel.monogram == "BN")
        #expect(viewModel.metadata == "United Kingdom · English")
        #expect(viewModel.summary == "Trusted")
    }
}

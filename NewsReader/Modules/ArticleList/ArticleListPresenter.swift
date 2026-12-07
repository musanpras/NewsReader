import Foundation
import Observation

@MainActor
@Observable
final class ArticleListPresenter: ArticleListPresenting {
    let title: String
    var searchText = "" {
        didSet { scheduleSearch() }
    }
    private(set) var activeQuery = ""

    @ObservationIgnored private let source: NewsSource
    @ObservationIgnored private let interactor: any ArticleListInteracting
    @ObservationIgnored private let router: any ArticleListRouting
    @ObservationIgnored private let paginator: Paginator<ArticleViewModel>
    @ObservationIgnored private let searchDebounce: Duration
    @ObservationIgnored private(set) var pendingSearch: Task<Void, Never>?

    init(
        source: NewsSource,
        interactor: any ArticleListInteracting,
        router: any ArticleListRouting,
        searchDebounce: Duration = .milliseconds(500)
    ) {
        title = source.name
        self.source = source
        self.interactor = interactor
        self.router = router
        self.searchDebounce = searchDebounce
        paginator = Paginator(fetcher: Self.makeFetcher(interactor: interactor, source: source, query: ""))
    }

    var articles: [ArticleViewModel] { paginator.items }
    var phase: PaginationPhase { paginator.phase }

    func onAppear() async {
        await paginator.loadIfNeeded()
    }

    func refresh() async {
        await paginator.reload()
    }

    func retry() async {
        await paginator.retry()
    }

    func didDisplay(_ article: ArticleViewModel) {
        paginator.loadMoreIfNeeded(currentItem: article)
    }

    func didSelect(_ article: ArticleViewModel) {
        router.showArticle(article)
    }

    /// Applies a query immediately (the debounced path ends up here too).
    func search(for rawQuery: String) async {
        let query = DisplayFormatter.normalizedQuery(rawQuery)
        guard query != activeQuery else { return }
        activeQuery = query
        await paginator.reload(using: Self.makeFetcher(interactor: interactor, source: source, query: query))
    }

    /// Server-side search costs quota, so keystrokes are debounced.
    private func scheduleSearch() {
        pendingSearch?.cancel()
        let query = searchText
        let debounce = searchDebounce
        pendingSearch = Task { [weak self] in
            if debounce > .zero {
                try? await Task.sleep(for: debounce)
            }
            guard !Task.isCancelled else { return }
            await self?.search(for: query)
        }
    }

    private nonisolated static func makeFetcher(
        interactor: any ArticleListInteracting,
        source: NewsSource,
        query: String
    ) -> Paginator<ArticleViewModel>.Fetcher {
        { page in
            let now = Date.now
            return try await interactor
                .fetchArticles(sourceID: source.id, query: query, page: page)
                .compactMapItems { ArticleViewModel(article: $0, fallbackSourceName: source.name, now: now) }
        }
    }
}

private extension Page {
    func compactMapItems<T: Sendable>(_ transform: (Item) -> T?) -> Page<T> {
        Page<T>(items: items.compactMap(transform), hasMore: hasMore)
    }
}

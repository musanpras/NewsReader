import Foundation
import Observation

@MainActor
@Observable
final class SourceListPresenter: SourceListPresenting {
    nonisolated static let pageSize = 15

    let title: String
    var searchText = "" {
        didSet { scheduleSearch() }
    }
    private(set) var activeQuery = ""

    @ObservationIgnored private let interactor: any SourceListInteracting
    @ObservationIgnored private let router: any SourceListRouting
    @ObservationIgnored private let paginator: Paginator<SourceViewModel>
    @ObservationIgnored private let searchDebounce: Duration
    @ObservationIgnored private(set) var pendingSearch: Task<Void, Never>?

    init(
        category: NewsCategory,
        interactor: any SourceListInteracting,
        router: any SourceListRouting,
        searchDebounce: Duration = .milliseconds(250)
    ) {
        title = CategoryViewModel(category: category).title
        self.interactor = interactor
        self.router = router
        self.searchDebounce = searchDebounce
        paginator = Paginator(fetcher: Self.makeFetcher(interactor: interactor, query: ""))
    }

    var sources: [SourceViewModel] { paginator.items }
    var phase: PaginationPhase { paginator.phase }

    func onAppear() async {
        await paginator.loadIfNeeded()
    }

    func refresh() async {
        await interactor.invalidateCache()
        await paginator.reload()
    }

    func retry() async {
        await paginator.retry()
    }

    func didDisplay(_ source: SourceViewModel) {
        paginator.loadMoreIfNeeded(currentItem: source)
    }

    func didSelect(_ source: SourceViewModel) {
        router.showArticles(for: source.source)
    }

    /// Applies a query immediately (the debounced path ends up here too).
    func search(for rawQuery: String) async {
        let query = DisplayFormatter.normalizedQuery(rawQuery)
        guard query != activeQuery else { return }
        activeQuery = query
        await paginator.reload(using: Self.makeFetcher(interactor: interactor, query: query))
    }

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
        interactor: any SourceListInteracting,
        query: String
    ) -> Paginator<SourceViewModel>.Fetcher {
        { page in
            try await interactor
                .fetchSources(matching: query, page: page, pageSize: pageSize)
                .map { SourceViewModel(source: $0) }
        }
    }
}

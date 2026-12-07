import Foundation
import Observation

/// One page of results plus whether another page exists.
struct Page<Item: Sendable>: Sendable {
    let items: [Item]
    let hasMore: Bool

    func map<T: Sendable>(_ transform: (Item) throws -> T) rethrows -> Page<T> {
        Page<T>(items: try items.map(transform), hasMore: hasMore)
    }
}

extension Page: Equatable where Item: Equatable {}

enum PaginationPhase: Equatable, Sendable {
    case idle
    case loading
    case loaded
    case failed(APIError)
}

/// Reusable engine behind every endless-scrolling list.
///
/// - Prefetches the next page when one of the last `prefetchDistance` items appears.
/// - Guarantees a single in-flight request and drops responses from superseded reloads.
/// - De-duplicates items by `id` (news feeds shift while paging, so an article can repeat),
///   which also keeps SwiftUI's `ForEach` identity stable.
/// - Keeps the current items visible while a pull-to-refresh is in progress.
/// - Skips ahead (bounded) when a page contributes no new items, since no row
///   would appear to trigger the next load and scrolling would stall.
@MainActor
@Observable
final class Paginator<Item: Identifiable & Sendable> where Item.ID: Sendable {
    typealias Fetcher = @Sendable (_ page: Int) async throws -> Page<Item>

    private(set) var items: [Item] = []
    private(set) var phase: PaginationPhase = .idle
    private(set) var hasMorePages = true

    @ObservationIgnored private var fetcher: Fetcher
    @ObservationIgnored private let prefetchDistance: Int
    @ObservationIgnored private let maxConsecutiveEmptyPages: Int
    @ObservationIgnored private var consecutiveEmptyPages = 0
    @ObservationIgnored private var nextPage = 1
    @ObservationIgnored private var failedPage: Int?
    @ObservationIgnored private var seenIDs = Set<Item.ID>()
    @ObservationIgnored private var generation = 0
    @ObservationIgnored private var inFlight: Task<Void, Never>?

    init(prefetchDistance: Int = 5, maxConsecutiveEmptyPages: Int = 3, fetcher: @escaping Fetcher) {
        self.prefetchDistance = max(1, prefetchDistance)
        self.maxConsecutiveEmptyPages = max(0, maxConsecutiveEmptyPages)
        self.fetcher = fetcher
    }

    var isLoading: Bool { phase == .loading }

    /// Loads the first page once; subsequent calls are no-ops.
    func loadIfNeeded() async {
        guard phase == .idle else { return }
        await reload()
    }

    /// Starts over from page 1, optionally with a new fetcher (e.g. a new search query).
    func reload(using newFetcher: Fetcher? = nil) async {
        if let newFetcher { fetcher = newFetcher }
        await startLoading(page: 1).value
    }

    /// Call from each row's `onAppear`. Triggers the next page near the end of the list.
    func loadMoreIfNeeded(currentItem item: Item) {
        guard hasMorePages, phase == .loaded else { return }
        guard items.suffix(prefetchDistance).contains(where: { $0.id == item.id }) else { return }
        startLoading(page: nextPage)
    }

    /// Retries whichever page failed last.
    func retry() async {
        await startLoading(page: failedPage ?? 1).value
    }

    /// Cancels in-flight work and ignores any late response.
    func cancel() {
        generation += 1
        inFlight?.cancel()
        inFlight = nil
        if phase == .loading { phase = items.isEmpty ? .idle : .loaded }
    }

    @discardableResult
    private func startLoading(page: Int) -> Task<Void, Never> {
        if page == 1 {
            // A reload supersedes anything in flight.
            inFlight?.cancel()
            generation += 1
        } else if let inFlight {
            return inFlight
        }

        let generation = self.generation
        let fetcher = self.fetcher
        phase = .loading

        let task = Task { [weak self] in
            let result: Result<Page<Item>, any Error>
            do {
                result = .success(try await fetcher(page))
            } catch {
                result = .failure(error)
            }
            self?.apply(result, page: page, generation: generation)
        }
        inFlight = task
        return task
    }

    private func apply(_ result: Result<Page<Item>, any Error>, page: Int, generation: Int) {
        guard generation == self.generation else { return }
        inFlight = nil

        switch result {
        case .success(let response):
            if page == 1 {
                items.removeAll(keepingCapacity: true)
                seenIDs.removeAll(keepingCapacity: true)
                consecutiveEmptyPages = 0
            }
            let freshItems = response.items.filter { seenIDs.insert($0.id).inserted }
            items.append(contentsOf: freshItems)
            nextPage = page + 1
            hasMorePages = response.hasMore
            failedPage = nil
            phase = .loaded

            consecutiveEmptyPages = freshItems.isEmpty ? consecutiveEmptyPages + 1 : 0
            if freshItems.isEmpty, hasMorePages, consecutiveEmptyPages <= maxConsecutiveEmptyPages {
                startLoading(page: nextPage)
            }

        case .failure(let error):
            let apiError = APIError(error)
            if apiError == .cancelled {
                phase = items.isEmpty ? .idle : .loaded
            } else {
                failedPage = page
                phase = .failed(apiError)
            }
        }
    }
}

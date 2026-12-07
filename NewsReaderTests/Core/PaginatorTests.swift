import Foundation
import Testing
@testable import NewsReader

@MainActor
struct PaginatorTests {
    struct Item: Identifiable, Equatable, Sendable {
        let id: Int
    }

    nonisolated private static func page(_ ids: ClosedRange<Int>, hasMore: Bool) -> Page<Item> {
        Page(items: ids.map(Item.init), hasMore: hasMore)
    }

    @Test func loadsFirstPageOnce() async {
        let calls = Locked(0)
        let paginator = Paginator<Item> { _ in
            calls.withValue { $0 += 1 }
            return Self.page(1...3, hasMore: true)
        }

        await paginator.loadIfNeeded()
        await paginator.loadIfNeeded()

        #expect(paginator.items.map(\.id) == [1, 2, 3])
        #expect(paginator.phase == .loaded)
        #expect(paginator.hasMorePages)
        #expect(calls.current == 1)
    }

    @Test func loadsNextPageWhenLastItemsAppear() async {
        let requestedPages = Locked<[Int]>([])
        let paginator = Paginator<Item>(prefetchDistance: 2) { page in
            requestedPages.withValue { $0.append(page) }
            return page == 1 ? Self.page(1...10, hasMore: true) : Self.page(11...20, hasMore: false)
        }
        await paginator.loadIfNeeded()

        // Far from the end: nothing happens.
        paginator.loadMoreIfNeeded(currentItem: Item(id: 3))
        #expect(paginator.phase == .loaded)

        // Inside the prefetch window: page 2 is requested exactly once.
        paginator.loadMoreIfNeeded(currentItem: Item(id: 9))
        paginator.loadMoreIfNeeded(currentItem: Item(id: 10))
        await waitUntil { paginator.phase == .loaded }

        #expect(requestedPages.current == [1, 2])
        #expect(paginator.items.count == 20)
        #expect(!paginator.hasMorePages)

        // No more pages: further triggers are ignored.
        paginator.loadMoreIfNeeded(currentItem: Item(id: 20))
        #expect(requestedPages.current == [1, 2])
    }

    @Test func dropsDuplicateItemsAcrossPages() async {
        let paginator = Paginator<Item>(prefetchDistance: 1) { page in
            page == 1 ? Self.page(1...3, hasMore: true) : Self.page(3...5, hasMore: false)
        }
        await paginator.loadIfNeeded()
        paginator.loadMoreIfNeeded(currentItem: Item(id: 3))
        await waitUntil { paginator.phase == .loaded }

        #expect(paginator.items.map(\.id) == [1, 2, 3, 4, 5])
    }

    @Test func reportsEmptyResult() async {
        let paginator = Paginator<Item> { _ in Page(items: [], hasMore: false) }

        await paginator.loadIfNeeded()

        #expect(paginator.items.isEmpty)
        #expect(paginator.phase == .loaded)
    }

    @Test func firstPageFailureThenRetrySucceeds() async {
        let shouldFail = Locked(true)
        let paginator = Paginator<Item> { _ in
            if shouldFail.current { throw APIError.offline }
            return Self.page(1...2, hasMore: false)
        }

        await paginator.loadIfNeeded()
        #expect(paginator.phase == .failed(.offline))
        #expect(paginator.items.isEmpty)

        shouldFail.withValue { $0 = false }
        await paginator.retry()

        #expect(paginator.phase == .loaded)
        #expect(paginator.items.map(\.id) == [1, 2])
    }

    @Test func nextPageFailureKeepsItemsAndRetriesSamePage() async {
        let requestedPages = Locked<[Int]>([])
        let failPageTwo = Locked(true)
        let paginator = Paginator<Item>(prefetchDistance: 1) { page in
            requestedPages.withValue { $0.append(page) }
            if page == 2, failPageTwo.current { throw APIError.timedOut }
            return page == 1 ? Self.page(1...2, hasMore: true) : Self.page(3...4, hasMore: false)
        }
        await paginator.loadIfNeeded()
        paginator.loadMoreIfNeeded(currentItem: Item(id: 2))
        await waitUntil { paginator.phase != .loading }

        #expect(paginator.phase == .failed(.timedOut))
        #expect(paginator.items.map(\.id) == [1, 2])

        // A failed page is not retried automatically by scrolling...
        paginator.loadMoreIfNeeded(currentItem: Item(id: 2))
        #expect(requestedPages.current == [1, 2])

        // ...only through an explicit retry.
        failPageTwo.withValue { $0 = false }
        await paginator.retry()
        #expect(requestedPages.current == [1, 2, 2])
        #expect(paginator.items.map(\.id) == [1, 2, 3, 4])
    }

    @Test func reloadReplacesItemsAndIgnoresStaleResponses() async {
        let gate = Gate()
        let callCount = Locked(0)
        let paginator = Paginator<Item> { _ in
            let call = callCount.withValue { count -> Int in
                count += 1
                return count
            }
            if call == 1 {
                await gate.wait()
                return Self.page(1...3, hasMore: true)
            }
            return Self.page(100...101, hasMore: false)
        }

        let staleLoad = Task { await paginator.reload() }
        await waitUntil { callCount.current == 1 }

        await paginator.reload()
        await gate.open()
        await staleLoad.value

        #expect(paginator.items.map(\.id) == [100, 101])
        #expect(!paginator.hasMorePages)
        #expect(paginator.phase == .loaded)
    }

    @Test func reloadWithNewFetcherStartsOver() async {
        let paginator = Paginator<Item> { _ in Self.page(1...2, hasMore: false) }
        await paginator.loadIfNeeded()

        await paginator.reload { _ in Self.page(7...8, hasMore: true) }

        #expect(paginator.items.map(\.id) == [7, 8])
        #expect(paginator.hasMorePages)
    }

    @Test func skipsAheadWhenPageAddsNothingNew() async {
        let requestedPages = Locked<[Int]>([])
        let paginator = Paginator<Item>(prefetchDistance: 1) { page in
            requestedPages.withValue { $0.append(page) }
            switch page {
            case 1: return Self.page(1...2, hasMore: true)
            case 2: return Self.page(1...2, hasMore: true) // only duplicates
            default: return Self.page(3...4, hasMore: false)
            }
        }
        await paginator.loadIfNeeded()

        paginator.loadMoreIfNeeded(currentItem: Item(id: 2))
        await waitUntil { paginator.items.count == 4 }

        #expect(requestedPages.current == [1, 2, 3])
        #expect(paginator.items.map(\.id) == [1, 2, 3, 4])
    }

    @Test func stopsSkippingAfterTooManyEmptyPages() async {
        let requestedPages = Locked<[Int]>([])
        let paginator = Paginator<Item>(maxConsecutiveEmptyPages: 2) { page in
            requestedPages.withValue { $0.append(page) }
            return Page(items: [], hasMore: true)
        }

        await paginator.loadIfNeeded()
        await waitUntil { requestedPages.current.count == 3 && paginator.phase == .loaded }

        #expect(requestedPages.current == [1, 2, 3])
        #expect(paginator.items.isEmpty)
    }

    @Test func cancellationReturnsToIdleWithoutError() async {
        let paginator = Paginator<Item> { _ in throw CancellationError() }

        await paginator.loadIfNeeded()

        #expect(paginator.phase == .idle)
    }
}

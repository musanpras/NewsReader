import Foundation
@testable import NewsReader

/// Thread-safe mutable box for test bookkeeping.
final class Locked<Value>: @unchecked Sendable {
    private let lock = NSLock()
    private var value: Value

    init(_ value: Value) { self.value = value }

    func withValue<T>(_ body: (inout Value) throws -> T) rethrows -> T {
        try lock.withLock { try body(&value) }
    }

    var current: Value { lock.withLock { value } }
}

/// `HTTPClient` that answers from canned JSON and records every endpoint it was asked for.
/// Decoding goes through the production decoder so fixtures also exercise the entities.
final class StubHTTPClient: HTTPClient {
    typealias Handler = @Sendable (Endpoint) throws -> Data

    private let handler: Handler
    private let recorded = Locked<[Endpoint]>([])

    init(handler: @escaping Handler) {
        self.handler = handler
    }

    convenience init(json: String) {
        self.init { _ in Data(json.utf8) }
    }

    convenience init(error: APIError) {
        self.init { _ in throw error }
    }

    var endpoints: [Endpoint] { recorded.current }

    func get<Response: Decodable & Sendable>(_ endpoint: Endpoint, as type: Response.Type) async throws -> Response {
        recorded.withValue { $0.append(endpoint) }
        let data = try handler(endpoint)
        do {
            return try JSONDecoder.newsAPI().decode(Response.self, from: data)
        } catch {
            throw APIError.decoding
        }
    }
}

/// Suspends callers until `open()` is called. Used to hold a request in flight.
actor Gate {
    private var isOpen = false
    private var waiters: [CheckedContinuation<Void, Never>] = []

    func wait() async {
        guard !isOpen else { return }
        await withCheckedContinuation { waiters.append($0) }
    }

    func open() {
        isOpen = true
        waiters.forEach { $0.resume() }
        waiters.removeAll()
    }
}

/// Yields until `condition` holds (bounded so a broken test fails instead of hanging).
@MainActor
func waitUntil(_ condition: @MainActor () -> Bool, maxYields: Int = 10_000) async {
    for _ in 0..<maxYields where !condition() {
        await Task.yield()
    }
}

@MainActor
final class URLOpenerSpy: URLOpening {
    private(set) var openedURLs: [URL] = []

    func open(_ url: URL) {
        openedURLs.append(url)
    }
}

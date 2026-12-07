import Foundation

/// NewsAPI returns every source of a category in one unpaginated response.
/// This interactor fetches once, caches, then serves search + paging locally,
/// which gives endless scrolling and instant search without extra quota usage.
actor SourceListInteractor: SourceListInteracting {
    private let client: any HTTPClient
    private let category: NewsCategory
    private var cachedSources: [NewsSource]?
    private var inFlight: Task<[NewsSource], any Error>?

    init(client: any HTTPClient, category: NewsCategory) {
        self.client = client
        self.category = category
    }

    func fetchSources(matching query: String, page: Int, pageSize: Int) async throws -> Page<NewsSource> {
        let sources = try await allSources()
        return Self.page(Self.filter(sources, matching: query), page: page, pageSize: pageSize)
    }

    func invalidateCache() {
        cachedSources = nil
        inFlight?.cancel()
        inFlight = nil
    }

    /// Coalesces concurrent callers into a single network request.
    private func allSources() async throws -> [NewsSource] {
        if let cachedSources { return cachedSources }
        if let inFlight { return try await inFlight.value }

        let client = self.client
        let endpoint = NewsEndpoint.sources(category: category)
        let task = Task<[NewsSource], any Error> {
            let response: SourcesResponse = try await client.get(endpoint)
            return response.sources.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
        }
        inFlight = task
        defer { inFlight = nil }

        let sources = try await task.value
        cachedSources = sources
        return sources
    }

    // MARK: - Pure helpers

    static func filter(_ sources: [NewsSource], matching rawQuery: String) -> [NewsSource] {
        let query = DisplayFormatter.normalizedQuery(rawQuery)
        guard !query.isEmpty else { return sources }
        let options: String.CompareOptions = [.caseInsensitive, .diacriticInsensitive]
        return sources.filter { source in
            source.name.range(of: query, options: options) != nil
                || source.description?.range(of: query, options: options) != nil
        }
    }

    static func page(_ sources: [NewsSource], page: Int, pageSize: Int) -> Page<NewsSource> {
        precondition(page >= 1 && pageSize >= 1, "Pages are 1-based and non-empty")
        let start = (page - 1) * pageSize
        guard start < sources.count else { return Page(items: [], hasMore: false) }
        let end = min(start + pageSize, sources.count)
        return Page(items: Array(sources[start..<end]), hasMore: end < sources.count)
    }
}

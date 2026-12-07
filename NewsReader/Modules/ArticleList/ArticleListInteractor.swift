import Foundation

/// Loads articles for one source.
///
/// `/everything` is the primary feed because it has the deepest history for
/// endless scrolling. NewsAPI doesn't index every source there, though, so when
/// the first page comes back empty the interactor switches to `/top-headlines`
/// and remembers that choice (per query) for the following pages.
actor ArticleListInteractor: ArticleListInteracting {
    enum Feed: Sendable {
        case everything
        case topHeadlines
    }

    private let client: any HTTPClient
    private let pageSize: Int
    private var feedByQuery: [String: Feed] = [:]

    init(client: any HTTPClient, pageSize: Int = NewsEndpoint.defaultPageSize) {
        self.client = client
        self.pageSize = pageSize
    }

    func fetchArticles(sourceID: String, query rawQuery: String, page: Int) async throws -> Page<Article> {
        let query = DisplayFormatter.normalizedQuery(rawQuery)
        do {
            if page == 1 {
                let response = try await fetch(.everything, sourceID: sourceID, query: query, page: page)
                if response.totalResults == 0 {
                    feedByQuery[query] = .topHeadlines
                    return makePage(try await fetch(.topHeadlines, sourceID: sourceID, query: query, page: page), page: page)
                }
                feedByQuery[query] = .everything
                return makePage(response, page: page)
            }
            let feed = feedByQuery[query] ?? .everything
            return makePage(try await fetch(feed, sourceID: sourceID, query: query, page: page), page: page)
        } catch APIError.resultLimitReached where page > 1 {
            // The free Developer plan caps results at 100; treat it as the natural end of the feed.
            return Page(items: [], hasMore: false)
        }
    }

    private func fetch(_ feed: Feed, sourceID: String, query: String, page: Int) async throws -> ArticlesResponse {
        let endpoint = switch feed {
        case .everything:
            NewsEndpoint.articles(sourceID: sourceID, query: query, page: page, pageSize: pageSize)
        case .topHeadlines:
            NewsEndpoint.topHeadlines(sourceID: sourceID, query: query, page: page, pageSize: pageSize)
        }
        return try await client.get(endpoint)
    }

    private func makePage(_ response: ArticlesResponse, page: Int) -> Page<Article> {
        let hasMore = !response.articles.isEmpty && page * pageSize < response.totalResults
        return Page(items: response.articles, hasMore: hasMore)
    }
}

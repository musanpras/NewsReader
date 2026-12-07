import Foundation

/// A transport-agnostic description of a GET request relative to the API base URL.
struct Endpoint: Sendable, Equatable {
    let path: String
    var queryItems: [URLQueryItem] = []

    func queryValue(for name: String) -> String? {
        queryItems.first { $0.name == name }?.value
    }
}

/// Factory for every NewsAPI endpoint the app talks to.
enum NewsEndpoint {
    static let defaultPageSize = 20

    /// `/top-headlines/sources` is not paginated by the API; the interactor
    /// pages it locally so the list still scrolls endlessly.
    static func sources(category: NewsCategory) -> Endpoint {
        Endpoint(path: "/top-headlines/sources", queryItems: [
            URLQueryItem(name: "category", value: category.rawValue),
        ])
    }

    /// Full article archive for one source, newest first, optionally filtered by keyword.
    static func articles(sourceID: String, query: String?, page: Int, pageSize: Int = defaultPageSize) -> Endpoint {
        var items = [
            URLQueryItem(name: "sources", value: sourceID),
            URLQueryItem(name: "sortBy", value: "publishedAt"),
            URLQueryItem(name: "page", value: String(page)),
            URLQueryItem(name: "pageSize", value: String(pageSize)),
        ]
        if let query, !query.isEmpty {
            items.append(URLQueryItem(name: "q", value: query))
        }
        return Endpoint(path: "/everything", queryItems: items)
    }

    /// Current headlines for one source. Used as a fallback because NewsAPI
    /// doesn't index every source in `/everything` (e.g. Ars Technica, Wired DE).
    static func topHeadlines(sourceID: String, query: String?, page: Int, pageSize: Int = defaultPageSize) -> Endpoint {
        var items = [
            URLQueryItem(name: "sources", value: sourceID),
            URLQueryItem(name: "page", value: String(page)),
            URLQueryItem(name: "pageSize", value: String(pageSize)),
        ]
        if let query, !query.isEmpty {
            items.append(URLQueryItem(name: "q", value: query))
        }
        return Endpoint(path: "/top-headlines", queryItems: items)
    }
}

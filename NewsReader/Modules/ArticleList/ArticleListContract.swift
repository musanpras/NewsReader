import Foundation
import Observation

protocol ArticleListInteracting: Sendable {
    func fetchArticles(sourceID: String, query: String, page: Int) async throws -> Page<Article>
}

@MainActor
protocol ArticleListRouting {
    func showArticle(_ article: ArticleViewModel)
}

@MainActor
protocol ArticleListPresenting: AnyObject, Observable {
    var title: String { get }
    var articles: [ArticleViewModel] { get }
    var phase: PaginationPhase { get }
    var searchText: String { get set }
    var activeQuery: String { get }

    func onAppear() async
    func refresh() async
    func retry() async
    func didDisplay(_ article: ArticleViewModel)
    func didSelect(_ article: ArticleViewModel)
}

/// Display-ready article. Also travels through navigation to the detail screen.
struct ArticleViewModel: Identifiable, Hashable, Sendable {
    let url: URL
    let title: String
    let summary: String?
    let sourceName: String
    let author: String?
    let imageURL: URL?
    let publishedText: String?

    var id: URL { url }

    /// Returns `nil` for articles that can't be displayed (removed or missing a valid link).
    init?(article: Article, fallbackSourceName: String, now: Date = .now, locale: Locale = .current) {
        guard
            let title = article.title?.trimmingCharacters(in: .whitespacesAndNewlines),
            !title.isEmpty,
            title != Self.removedMarker,
            let rawURL = article.url,
            let url = URL(string: rawURL),
            let scheme = url.scheme?.lowercased(),
            scheme == "http" || scheme == "https"
        else { return nil }

        self.url = url
        self.title = title
        let summary = article.description?.trimmingCharacters(in: .whitespacesAndNewlines)
        self.summary = summary?.isEmpty == false ? summary : nil
        sourceName = article.source?.name ?? fallbackSourceName
        let author = article.author?.trimmingCharacters(in: .whitespacesAndNewlines)
        // Some feeds put a URL in the author field; it's noise in the UI.
        self.author = author.flatMap { $0.isEmpty || $0.hasPrefix("http") ? nil : $0 }
        imageURL = article.urlToImage.flatMap(URL.init(string:)).flatMap(Self.secure)
        publishedText = DisplayFormatter.publishedDate(article.publishedAt, relativeTo: now, locale: locale)
    }

    /// NewsAPI's placeholder for articles taken down by the publisher.
    static let removedMarker = "[Removed]"

    /// Upgrades `http` to `https` so App Transport Security doesn't block the request.
    static func secure(_ url: URL) -> URL? {
        guard var components = URLComponents(url: url, resolvingAgainstBaseURL: false) else { return nil }
        if components.scheme?.lowercased() == "http" { components.scheme = "https" }
        guard components.scheme == "https" else { return nil }
        return components.url
    }
}

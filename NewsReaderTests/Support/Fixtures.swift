import Foundation
@testable import NewsReader

enum Fixtures {
    static func sourcesJSON(_ sources: [(id: String, name: String, description: String)]) -> String {
        let items = sources.map { source in
            """
            {"id":"\(source.id)","name":"\(source.name)","description":"\(source.description)",
             "url":"https://\(source.id).example.com","category":"general","language":"en","country":"us"}
            """
        }
        return #"{"status":"ok","sources":["# + items.joined(separator: ",") + "]}"
    }

    static let sampleSources = sourcesJSON([
        ("bbc-news", "BBC News", "Trusted world and UK news"),
        ("abc-news", "ABC News", "Your trusted source for breaking news"),
        ("le-monde", "Le Monde", "Actualités en France et dans le monde"),
        ("cnn", "CNN", "View the latest news and breaking news today"),
    ])

    static func articlesJSON(totalResults: Int, titles: [String]) -> String {
        let items = titles.enumerated().map { index, title in
            """
            {"source":{"id":"bbc-news","name":"BBC News"},"author":"Reporter \(index)","title":"\(title)",
             "description":"Summary \(index)","url":"https://www.bbc.co.uk/news/\(index)-\(title.hashValue)",
             "urlToImage":"http://ichef.bbci.co.uk/\(index).jpg","publishedAt":"2026-12-03T10:00:00Z","content":"Body"}
            """
        }
        return #"{"status":"ok","totalResults":"# + "\(totalResults)" + #","articles":["# + items.joined(separator: ",") + "]}"
    }

    static let bbc = NewsSource(id: "bbc-news", name: "BBC News", description: "Trusted", url: nil, category: "general", language: "en", country: "gb")

    static func source(_ id: String, name: String, description: String? = nil) -> NewsSource {
        NewsSource(id: id, name: name, description: description)
    }

    static func article(title: String?, url: String? = "https://example.com/a", author: String? = nil, image: String? = nil, sourceName: String? = "BBC News") -> Article {
        Article(
            source: Article.Source(id: nil, name: sourceName),
            author: author,
            title: title,
            description: "desc",
            url: url,
            urlToImage: image,
            publishedAt: Date(timeIntervalSince1970: 1_700_000_000)
        )
    }
}

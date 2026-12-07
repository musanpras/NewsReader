import Foundation

struct Article: Hashable, Sendable, Decodable {
    struct Source: Hashable, Sendable, Decodable {
        let id: String?
        let name: String?
    }

    let source: Source?
    let author: String?
    let title: String?
    let description: String?
    let url: String?
    let urlToImage: String?
    let publishedAt: Date?
    let content: String?

    private enum CodingKeys: String, CodingKey {
        case source, author, title, description, url, urlToImage, publishedAt, content
    }

    init(
        source: Source? = nil,
        author: String? = nil,
        title: String?,
        description: String? = nil,
        url: String?,
        urlToImage: String? = nil,
        publishedAt: Date? = nil,
        content: String? = nil
    ) {
        self.source = source
        self.author = author
        self.title = title
        self.description = description
        self.url = url
        self.urlToImage = urlToImage
        self.publishedAt = publishedAt
        self.content = content
    }

    /// Lenient decoding: a single malformed date must not fail the whole page.
    init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        source = try container.decodeIfPresent(Source.self, forKey: .source)
        author = try container.decodeIfPresent(String.self, forKey: .author)
        title = try container.decodeIfPresent(String.self, forKey: .title)
        description = try container.decodeIfPresent(String.self, forKey: .description)
        url = try container.decodeIfPresent(String.self, forKey: .url)
        urlToImage = try container.decodeIfPresent(String.self, forKey: .urlToImage)
        publishedAt = try? container.decodeIfPresent(Date.self, forKey: .publishedAt)
        content = try container.decodeIfPresent(String.self, forKey: .content)
    }
}

struct ArticlesResponse: Decodable, Sendable {
    let status: String
    let totalResults: Int
    let articles: [Article]
}

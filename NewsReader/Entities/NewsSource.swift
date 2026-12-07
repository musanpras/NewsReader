import Foundation

struct NewsSource: Identifiable, Hashable, Sendable, Decodable {
    let id: String
    let name: String
    let description: String?
    let url: String?
    let category: String?
    let language: String?
    let country: String?

    init(
        id: String,
        name: String,
        description: String? = nil,
        url: String? = nil,
        category: String? = nil,
        language: String? = nil,
        country: String? = nil
    ) {
        self.id = id
        self.name = name
        self.description = description
        self.url = url
        self.category = category
        self.language = language
        self.country = country
    }
}

struct SourcesResponse: Decodable, Sendable {
    let status: String
    let sources: [NewsSource]
}

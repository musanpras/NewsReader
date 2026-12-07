import Foundation
import Testing
@testable import NewsReader

/// Serialized because `URLProtocolStub` holds global state.
@Suite(.serialized)
struct NewsAPIHTTPClientTests {
    private func makeClient(apiKey: String? = "KEY123") -> NewsAPIHTTPClient {
        NewsAPIHTTPClient(
            configuration: APIConfiguration(baseURL: URL(string: "https://newsapi.org/v2")!, apiKey: apiKey),
            session: URLProtocolStub.makeSession()
        )
    }

    @Test func decodesResponseAndAuthenticatesWithHeader() async throws {
        URLProtocolStub.stub(.http(statusCode: 200, body: Fixtures.sampleSources))

        let response: SourcesResponse = try await makeClient().get(NewsEndpoint.sources(category: .technology))

        #expect(response.sources.count == 4)
        let request = try #require(URLProtocolStub.recordedRequests.first)
        #expect(request.value(forHTTPHeaderField: "X-Api-Key") == "KEY123")
        #expect(request.url?.absoluteString == "https://newsapi.org/v2/top-headlines/sources?category=technology")
        #expect(request.url?.query()?.contains("KEY123") == false)
    }

    @Test func decodesArticleDates() async throws {
        URLProtocolStub.stub(.http(statusCode: 200, body: Fixtures.articlesJSON(totalResults: 1, titles: ["Hello"])))

        let response: ArticlesResponse = try await makeClient().get(NewsEndpoint.articles(sourceID: "bbc-news", query: nil, page: 1))

        #expect(response.articles.first?.publishedAt == DisplayFormatter.timestamp(from: "2026-12-03T10:00:00Z"))
    }

    @Test func missingKeyFailsWithoutHittingTheNetwork() async {
        URLProtocolStub.stub(.http(statusCode: 200, body: Fixtures.sampleSources))

        await #expect(throws: APIError.missingAPIKey) {
            let _: SourcesResponse = try await makeClient(apiKey: nil).get(NewsEndpoint.sources(category: .general))
        }
        #expect(URLProtocolStub.recordedRequests.isEmpty)
    }

    @Test(arguments: [
        (401, #"{"status":"error","code":"apiKeyInvalid","message":"Your API key is invalid."}"#, APIError.unauthorized(message: "Your API key is invalid.")),
        (429, #"{"status":"error","code":"rateLimited","message":"Too many requests."}"#, APIError.rateLimited),
        (426, #"{"status":"error","code":"maximumResultsReached","message":"Limit."}"#, APIError.resultLimitReached),
        (400, #"{"status":"error","code":"parameterInvalid","message":"Bad param."}"#, APIError.server(statusCode: 400, code: "parameterInvalid", message: "Bad param.")),
        (500, "<html>down</html>", APIError.server(statusCode: 500, code: nil, message: nil)),
    ])
    func mapsNewsAPIErrors(statusCode: Int, body: String, expected: APIError) async {
        URLProtocolStub.stub(.http(statusCode: statusCode, body: body))

        await #expect(throws: expected) {
            let _: SourcesResponse = try await makeClient().get(NewsEndpoint.sources(category: .general))
        }
    }

    @Test(arguments: [
        (URLError.Code.notConnectedToInternet, APIError.offline),
        (URLError.Code.timedOut, APIError.timedOut),
        (URLError.Code.cannotConnectToHost, APIError.cannotReachServer),
    ])
    func mapsTransportErrors(code: URLError.Code, expected: APIError) async {
        URLProtocolStub.stub(.failure(code))

        await #expect(throws: expected) {
            let _: SourcesResponse = try await makeClient().get(NewsEndpoint.sources(category: .general))
        }
    }

    @Test func malformedPayloadThrowsDecodingError() async {
        URLProtocolStub.stub(.http(statusCode: 200, body: "[]"))

        await #expect(throws: APIError.decoding) {
            let _: SourcesResponse = try await makeClient().get(NewsEndpoint.sources(category: .general))
        }
    }
}

struct APIConfigurationTests {
    @Test(arguments: [nil, "", "  ", "$(NEWS_API_KEY)"] as [String?])
    func rejectsEmptyOrUnresolvedKeys(raw: String?) {
        #expect(APIConfiguration.sanitized(raw) == nil)
    }

    @Test func trimsValidKey() {
        #expect(APIConfiguration.sanitized(" abc ") == "abc")
    }
}

struct EndpointTests {
    @Test func articlesEndpointIncludesQueryOnlyWhenPresent() {
        let plain = NewsEndpoint.articles(sourceID: "cnn", query: nil, page: 2, pageSize: 10)
        #expect(plain.path == "/everything")
        #expect(plain.queryValue(for: "sources") == "cnn")
        #expect(plain.queryValue(for: "page") == "2")
        #expect(plain.queryValue(for: "pageSize") == "10")
        #expect(plain.queryValue(for: "sortBy") == "publishedAt")
        #expect(plain.queryValue(for: "q") == nil)

        #expect(NewsEndpoint.articles(sourceID: "cnn", query: "", page: 1).queryValue(for: "q") == nil)
        #expect(NewsEndpoint.articles(sourceID: "cnn", query: "ai", page: 1).queryValue(for: "q") == "ai")
    }
}

struct DisplayFormatterTests {
    @Test func normalisesQueries() {
        #expect(DisplayFormatter.normalizedQuery("  climate   change \n") == "climate change")
        #expect(DisplayFormatter.normalizedQuery("   ") == "")
    }

    @Test func buildsMonograms() {
        #expect(DisplayFormatter.monogram("BBC News") == "BN")
        #expect(DisplayFormatter.monogram("CNN") == "C")
        #expect(DisplayFormatter.monogram("Al Jazeera English") == "AJ")
        #expect(DisplayFormatter.monogram("—") == "?")
    }

    @Test func publishedDateIsRelativeWithinAWeek() {
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        let locale = Locale(identifier: "en_US")

        #expect(DisplayFormatter.publishedDate(now.addingTimeInterval(-3 * 3600), relativeTo: now, locale: locale) == "3 hours ago")
        #expect(DisplayFormatter.publishedDate(now.addingTimeInterval(-30 * 86400), relativeTo: now, locale: locale)?.contains("ago") == false)
        #expect(DisplayFormatter.publishedDate(nil, relativeTo: now) == nil)
    }
}

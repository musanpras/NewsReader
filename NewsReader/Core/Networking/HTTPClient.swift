import Foundation
import OSLog

/// Abstraction over the network used by every interactor.
/// Implementations must only ever throw `APIError`.
protocol HTTPClient: Sendable {
    func get<Response: Decodable & Sendable>(_ endpoint: Endpoint, as type: Response.Type) async throws -> Response
}

extension HTTPClient {
    func get<Response: Decodable & Sendable>(_ endpoint: Endpoint) async throws -> Response {
        try await get(endpoint, as: Response.self)
    }
}

extension JSONDecoder {
    static func newsAPI() -> JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .custom { decoder in
            let container = try decoder.singleValueContainer()
            let raw = try container.decode(String.self)
            guard let date = DisplayFormatter.timestamp(from: raw) else {
                throw DecodingError.dataCorruptedError(in: container, debugDescription: "Invalid ISO-8601 date: \(raw)")
            }
            return date
        }
        return decoder
    }
}

/// `URLSession` backed client for NewsAPI.
final class NewsAPIHTTPClient: HTTPClient {
    private let configuration: APIConfiguration
    private let session: URLSession
    private let logger = Logger(subsystem: Bundle.main.bundleIdentifier ?? "NewsReader", category: "Networking")

    init(configuration: APIConfiguration, session: URLSession = .shared) {
        self.configuration = configuration
        self.session = session
    }

    func get<Response: Decodable & Sendable>(_ endpoint: Endpoint, as type: Response.Type) async throws -> Response {
        let request = try makeRequest(for: endpoint)

        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await session.data(for: request)
        } catch {
            throw APIError(error)
        }

        guard let httpResponse = response as? HTTPURLResponse else {
            throw APIError.invalidResponse
        }
        guard (200..<300).contains(httpResponse.statusCode) else {
            let body = try? JSONDecoder.newsAPI().decode(NewsAPIErrorResponse.self, from: data)
            logger.error("HTTP \(httpResponse.statusCode) [\(body?.code ?? "-", privacy: .public)] for \(endpoint.path, privacy: .public)")
            throw APIError(statusCode: httpResponse.statusCode, code: body?.code, message: body?.message)
        }

        do {
            return try JSONDecoder.newsAPI().decode(Response.self, from: data)
        } catch {
            logger.error("Decoding \(Response.self) failed: \(String(describing: error), privacy: .public)")
            throw APIError.decoding
        }
    }

    func makeRequest(for endpoint: Endpoint) throws(APIError) -> URLRequest {
        guard let apiKey = configuration.apiKey else { throw .missingAPIKey }

        let url = configuration.baseURL.appending(path: endpoint.path)
        guard var components = URLComponents(url: url, resolvingAgainstBaseURL: false) else {
            throw .invalidRequest
        }
        components.queryItems = endpoint.queryItems.isEmpty ? nil : endpoint.queryItems
        guard let resolvedURL = components.url else { throw .invalidRequest }

        var request = URLRequest(url: resolvedURL, timeoutInterval: 20)
        request.httpMethod = "GET"
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        // Header auth keeps the key out of URLs, logs and caches.
        request.setValue(apiKey, forHTTPHeaderField: "X-Api-Key")
        return request
    }
}

/// `{"status":"error","code":"apiKeyInvalid","message":"..."}`
private struct NewsAPIErrorResponse: Decodable {
    let status: String?
    let code: String?
    let message: String?
}

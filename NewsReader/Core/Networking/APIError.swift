import Foundation

/// Every failure leaving the networking layer is normalised into an `APIError`,
/// so presenters can react to *what went wrong* without knowing about
/// `URLError`, HTTP status codes or NewsAPI error codes.
enum APIError: Error, Equatable, Sendable {
    case missingAPIKey
    case invalidRequest
    case offline
    case timedOut
    case cannotReachServer
    case cancelled
    case unauthorized(message: String?)
    case rateLimited
    /// The plan's result window was exhausted (NewsAPI `maximumResultsReached`).
    case resultLimitReached
    case server(statusCode: Int, code: String?, message: String?)
    case invalidResponse
    case decoding
    case unknown(message: String)

    /// Maps any thrown error into an `APIError`.
    init(_ error: any Error) {
        switch error {
        case let apiError as APIError:
            self = apiError
        case is CancellationError:
            self = .cancelled
        case let urlError as URLError:
            self.init(urlError: urlError)
        default:
            self = .unknown(message: error.localizedDescription)
        }
    }

    init(urlError: URLError) {
        switch urlError.code {
        case .notConnectedToInternet, .networkConnectionLost, .dataNotAllowed, .internationalRoamingOff:
            self = .offline
        case .timedOut:
            self = .timedOut
        case .cancelled:
            self = .cancelled
        case .cannotFindHost, .cannotConnectToHost, .dnsLookupFailed, .secureConnectionFailed:
            self = .cannotReachServer
        case .badURL, .unsupportedURL:
            self = .invalidRequest
        default:
            self = .unknown(message: urlError.localizedDescription)
        }
    }

    /// Maps a NewsAPI error response. See https://newsapi.org/docs/errors
    init(statusCode: Int, code: String?, message: String?) {
        switch (statusCode, code) {
        case (_, "apiKeyMissing"):
            self = .missingAPIKey
        case (401, _), (_, "apiKeyInvalid"), (_, "apiKeyDisabled"), (_, "apiKeyExhausted"):
            self = .unauthorized(message: message)
        case (429, _), (_, "rateLimited"):
            self = .rateLimited
        case (_, "maximumResultsReached"):
            self = .resultLimitReached
        default:
            self = .server(statusCode: statusCode, code: code, message: message)
        }
    }

    /// Whether retrying the same request can reasonably succeed.
    var isRetryable: Bool {
        switch self {
        case .missingAPIKey, .unauthorized, .invalidRequest, .resultLimitReached:
            false
        default:
            true
        }
    }
}

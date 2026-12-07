import Foundation

/// User-facing copy for every error case.
extension APIError {
    var title: String {
        switch self {
        case .missingAPIKey: String(localized: "Missing API Key")
        case .offline: String(localized: "You're Offline")
        case .timedOut: String(localized: "Request Timed Out")
        case .cannotReachServer: String(localized: "Server Unreachable")
        case .unauthorized: String(localized: "Access Denied")
        case .rateLimited: String(localized: "Too Many Requests")
        case .resultLimitReached: String(localized: "No More Results")
        default: String(localized: "Something Went Wrong")
        }
    }

    var message: String {
        switch self {
        case .missingAPIKey:
            String(localized: "Add your NewsAPI key to Config/Secrets.xcconfig and rebuild the app.")
        case .offline:
            String(localized: "Check your internet connection and try again.")
        case .timedOut:
            String(localized: "The server took too long to respond.")
        case .cannotReachServer:
            String(localized: "We couldn't connect to NewsAPI. Please try again shortly.")
        case .unauthorized(let message):
            message ?? String(localized: "Your API key was rejected.")
        case .rateLimited:
            String(localized: "The daily request limit was reached. Please try again later.")
        case .resultLimitReached:
            String(localized: "Your NewsAPI plan doesn't allow loading more results.")
        case .server(let statusCode, _, let message):
            message ?? String(localized: "The server returned an error (\(statusCode)).")
        case .decoding, .invalidResponse:
            String(localized: "We received an unexpected response from the server.")
        case .invalidRequest:
            String(localized: "The request could not be created.")
        case .cancelled:
            String(localized: "The request was cancelled.")
        case .unknown(let message):
            message
        }
    }

    var systemImage: String {
        switch self {
        case .missingAPIKey, .unauthorized: "key.slash"
        case .offline: "wifi.slash"
        case .timedOut: "clock.badge.exclamationmark"
        case .cannotReachServer: "icloud.slash"
        case .rateLimited, .resultLimitReached: "hourglass"
        default: "exclamationmark.triangle"
        }
    }
}

import Foundation

/// Static configuration for NewsAPI.
struct APIConfiguration: Sendable, Equatable {
    let baseURL: URL
    let apiKey: String?

    static let infoPlistKey = "NewsAPIKey"

    init(baseURL: URL, apiKey: String?) {
        self.baseURL = baseURL
        self.apiKey = Self.sanitized(apiKey)
    }

    static func newsAPI(bundle: Bundle = .main) -> APIConfiguration {
        APIConfiguration(
            baseURL: URL(string: "https://newsapi.org/v2")!,
            apiKey: bundle.object(forInfoDictionaryKey: infoPlistKey) as? String
        )
    }

    /// Returns `nil` for empty or unresolved build-setting values.
    static func sanitized(_ raw: String?) -> String? {
        let value = raw?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        guard !value.isEmpty, !value.hasPrefix("$(") else { return nil }
        return value
    }
}

import Foundation

/// Composition root. Owns long-lived dependencies and hands them to module builders.
@MainActor
final class AppContainer {
    let httpClient: any HTTPClient
    let navigator: Navigator
    let urlOpener: any URLOpening

    init(httpClient: any HTTPClient, navigator: Navigator = Navigator(), urlOpener: any URLOpening = SystemURLOpener()) {
        self.httpClient = httpClient
        self.navigator = navigator
        self.urlOpener = urlOpener
    }

    static func live() -> AppContainer {
        let sessionConfiguration = URLSessionConfiguration.default
        sessionConfiguration.requestCachePolicy = .useProtocolCachePolicy
        sessionConfiguration.urlCache = URLCache(memoryCapacity: 20 * 1024 * 1024, diskCapacity: 100 * 1024 * 1024)

        return AppContainer(
            httpClient: NewsAPIHTTPClient(
                configuration: .newsAPI(),
                session: URLSession(configuration: sessionConfiguration)
            )
        )
    }
}

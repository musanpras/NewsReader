import Foundation
import Observation

protocol ArticleDetailInteracting: Sendable {
    /// The URL the web view should load (upgraded to HTTPS when possible).
    func loadableURL(for article: ArticleViewModel) -> URL
    /// Classifies a web view failure: `nil` means it's benign and should be ignored.
    func classify(_ error: any Error) -> APIError?
}

@MainActor
protocol ArticleDetailRouting {
    func openExternally(_ url: URL)
}

enum WebPageState: Equatable, Sendable {
    case loading(progress: Double)
    case loaded
    case failed(APIError)
}

@MainActor
protocol ArticleDetailPresenting: AnyObject, Observable {
    var article: ArticleViewModel { get }
    var url: URL { get }
    var state: WebPageState { get }
    /// Incremented to ask the web view to reload.
    var reloadToken: Int { get }

    func webViewDidStartLoading()
    func webViewDidUpdateProgress(_ progress: Double)
    func webViewDidFinishLoading()
    func webViewDidFail(_ error: any Error)
    func retry()
    func didTapOpenInBrowser()
    func didRequestExternalURL(_ url: URL)
}

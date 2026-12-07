import SwiftUI
import WebKit

/// `WKWebView` wrapper that reports loading events instead of owning state,
/// so the presenter stays the single source of truth.
struct ArticleWebView: UIViewRepresentable {
    enum Event {
        case didStart
        case progress(Double)
        case didFinish
        case didFail(any Error)
        case openExternally(URL)
    }

    let url: URL
    let reloadToken: Int
    let onEvent: (Event) -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(onEvent: onEvent)
    }

    func makeUIView(context: Context) -> WKWebView {
        let configuration = WKWebViewConfiguration()
        configuration.allowsInlineMediaPlayback = true
        configuration.defaultWebpagePreferences.preferredContentMode = .mobile

        let webView = WKWebView(frame: .zero, configuration: configuration)
        webView.navigationDelegate = context.coordinator
        webView.uiDelegate = context.coordinator
        webView.allowsLinkPreview = true
        context.coordinator.observeProgress(of: webView)
        return webView
    }

    func updateUIView(_ webView: WKWebView, context: Context) {
        let coordinator = context.coordinator
        coordinator.onEvent = onEvent

        let needsLoad = coordinator.loadedURL != url || coordinator.loadedReloadToken != reloadToken
        guard needsLoad else { return }

        let isRetry = coordinator.loadedURL == url
        coordinator.loadedURL = url
        coordinator.loadedReloadToken = reloadToken
        if isRetry, webView.url != nil {
            webView.reload()
        } else {
            webView.load(URLRequest(url: url))
        }
    }

    static func dismantleUIView(_ webView: WKWebView, coordinator: Coordinator) {
        webView.stopLoading()
        coordinator.stopObserving()
    }

    @MainActor
    final class Coordinator: NSObject, WKNavigationDelegate, WKUIDelegate {
        var onEvent: (Event) -> Void
        var loadedURL: URL?
        var loadedReloadToken: Int?
        private var progressObservation: NSKeyValueObservation?

        init(onEvent: @escaping (Event) -> Void) {
            self.onEvent = onEvent
        }

        func observeProgress(of webView: WKWebView) {
            progressObservation = webView.observe(\.estimatedProgress, options: [.new]) { [weak self] webView, _ in
                // WKWebView publishes KVO changes on the main thread.
                MainActor.assumeIsolated {
                    self?.onEvent(.progress(webView.estimatedProgress))
                }
            }
        }

        func stopObserving() {
            progressObservation?.invalidate()
            progressObservation = nil
        }

        func webView(_ webView: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!) {
            onEvent(.didStart)
        }

        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            onEvent(.didFinish)
        }

        func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: any Error) {
            onEvent(.didFail(error))
        }

        func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: any Error) {
            onEvent(.didFail(error))
        }

        func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction) async -> WKNavigationActionPolicy {
            guard let url = navigationAction.request.url else { return .cancel }
            switch url.scheme?.lowercased() {
            case "http", "https", "about", "data", "blob":
                return .allow
            default:
                // mailto:, tel:, app deep links, App Store links…
                onEvent(.openExternally(url))
                return .cancel
            }
        }

        // Links with target="_blank" open in the same web view.
        func webView(
            _ webView: WKWebView,
            createWebViewWith configuration: WKWebViewConfiguration,
            for navigationAction: WKNavigationAction,
            windowFeatures: WKWindowFeatures
        ) -> WKWebView? {
            if navigationAction.targetFrame == nil {
                webView.load(navigationAction.request)
            }
            return nil
        }
    }
}

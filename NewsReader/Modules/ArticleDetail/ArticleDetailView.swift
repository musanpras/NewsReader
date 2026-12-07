import SwiftUI

struct ArticleDetailView<Presenter: ArticleDetailPresenting>: View {
    @State private var presenter: Presenter

    init(presenter: Presenter) {
        _presenter = State(initialValue: presenter)
    }

    var body: some View {
        ArticleWebView(url: presenter.url, reloadToken: presenter.reloadToken) { event in
            switch event {
            case .didStart: presenter.webViewDidStartLoading()
            case .progress(let value): presenter.webViewDidUpdateProgress(value)
            case .didFinish: presenter.webViewDidFinishLoading()
            case .didFail(let error): presenter.webViewDidFail(error)
            case .openExternally(let url): presenter.didRequestExternalURL(url)
            }
        }
        .ignoresSafeArea(edges: .bottom)
        .overlay(alignment: .top) {
            if case .loading(let progress) = presenter.state {
                ProgressView(value: progress)
                    .progressViewStyle(.linear)
                    .accessibilityLabel("Loading article")
            }
        }
        .overlay {
            if case .failed(let error) = presenter.state {
                failureView(error)
            }
        }
        .navigationTitle(presenter.article.sourceName)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItemGroup(placement: .topBarTrailing) {
                ShareLink(item: presenter.article.url, subject: Text(presenter.article.title)) {
                    Label("Share", systemImage: "square.and.arrow.up")
                }
                Button("Open in Safari", systemImage: "safari") {
                    presenter.didTapOpenInBrowser()
                }
            }
        }
    }

    private func failureView(_ error: APIError) -> some View {
        ContentUnavailableView {
            Label(error.title, systemImage: error.systemImage)
        } description: {
            Text(error.message)
        } actions: {
            Button("Try Again") { presenter.retry() }
                .buttonStyle(.borderedProminent)
            Button("Open in Safari") { presenter.didTapOpenInBrowser() }
                .buttonStyle(.bordered)
        }
        .background(Color(.systemBackground))
    }
}

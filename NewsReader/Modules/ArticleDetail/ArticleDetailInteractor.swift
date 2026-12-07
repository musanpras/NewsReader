import Foundation
import WebKit

struct ArticleDetailInteractor: ArticleDetailInteracting {
    func loadableURL(for article: ArticleViewModel) -> URL {
        ArticleViewModel.secure(article.url) ?? article.url
    }

    func classify(_ error: any Error) -> APIError? {
        let nsError = error as NSError
        switch (nsError.domain, nsError.code) {
        // A new navigation replaced the current one (e.g. a redirect or tapping a link).
        case (NSURLErrorDomain, NSURLErrorCancelled):
            return nil
        // "Frame load interrupted": WebKit hands the URL to another handler (downloads, app links).
        case (WKError.errorDomain, 102):
            return nil
        default:
            return APIError(error)
        }
    }
}

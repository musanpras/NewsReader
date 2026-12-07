import Observation
import UIKit

/// Every destination reachable through the navigation stack.
enum Route: Hashable {
    case sources(NewsCategory)
    case articles(NewsSource)
    case articleDetail(ArticleViewModel)
}

/// Owns the navigation stack. Module routers push routes onto it, so
/// navigation stays out of views and is easy to assert in tests.
@MainActor
@Observable
final class Navigator {
    var path: [Route] = []

    func push(_ route: Route) {
        path.append(route)
    }

    func pop() {
        guard !path.isEmpty else { return }
        path.removeLast()
    }
}

/// Opens URLs outside the app (Safari, mail, other apps).
@MainActor
protocol URLOpening {
    func open(_ url: URL)
}

struct SystemURLOpener: URLOpening {
    func open(_ url: URL) {
        UIApplication.shared.open(url)
    }
}

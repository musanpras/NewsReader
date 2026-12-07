import SwiftUI

@main
struct NewsReaderApp: App {
    @State private var container = AppContainer.live()

    var body: some Scene {
        WindowGroup {
            RootView(container: container)
        }
    }
}

struct RootView: View {
    let container: AppContainer

    var body: some View {
        @Bindable var navigator = container.navigator

        NavigationStack(path: $navigator.path) {
            CategoryListModule.build(container: container)
                .navigationDestination(for: Route.self) { route in
                    destination(for: route)
                }
        }
    }

    @ViewBuilder
    private func destination(for route: Route) -> some View {
        switch route {
        case .sources(let category):
            SourceListModule.build(category: category, container: container)
        case .articles(let source):
            ArticleListModule.build(source: source, container: container)
        case .articleDetail(let article):
            ArticleDetailModule.build(article: article, container: container)
        }
    }
}

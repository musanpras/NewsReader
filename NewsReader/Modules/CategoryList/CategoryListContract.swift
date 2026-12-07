import Foundation
import Observation

// VIPER contract for the Category List module.
//
// View ──intents──▶ Presenter ──▶ Interactor (data / business rules)
//   ▲                  │
//   └──observes state──┘──▶ Router (navigation)

protocol CategoryListInteracting: Sendable {
    func fetchCategories() -> [NewsCategory]
}

@MainActor
protocol CategoryListRouting {
    func showSources(for category: NewsCategory)
}

@MainActor
protocol CategoryListPresenting: AnyObject, Observable {
    var categories: [CategoryViewModel] { get }

    func onAppear()
    func didSelect(_ category: CategoryViewModel)
}

struct CategoryViewModel: Identifiable, Hashable, Sendable {
    let category: NewsCategory
    let title: String
    let subtitle: String
    let systemImage: String

    var id: NewsCategory { category }

    init(category: NewsCategory) {
        self.category = category
        switch category {
        case .business:
            title = String(localized: "Business")
            subtitle = String(localized: "Markets, companies and the economy")
            systemImage = "chart.line.uptrend.xyaxis"
        case .entertainment:
            title = String(localized: "Entertainment")
            subtitle = String(localized: "Film, TV, music and culture")
            systemImage = "film"
        case .general:
            title = String(localized: "General")
            subtitle = String(localized: "Top stories from around the world")
            systemImage = "globe"
        case .health:
            title = String(localized: "Health")
            subtitle = String(localized: "Medicine, wellness and research")
            systemImage = "cross.case"
        case .science:
            title = String(localized: "Science")
            subtitle = String(localized: "Discoveries, space and the environment")
            systemImage = "atom"
        case .sports:
            title = String(localized: "Sports")
            subtitle = String(localized: "Scores, transfers and analysis")
            systemImage = "sportscourt"
        case .technology:
            title = String(localized: "Technology")
            subtitle = String(localized: "Gadgets, software and the internet")
            systemImage = "cpu"
        }
    }
}

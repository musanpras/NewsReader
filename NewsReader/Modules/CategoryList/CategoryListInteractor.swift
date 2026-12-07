import Foundation

/// NewsAPI has a fixed, documented category list, so it's provided locally
/// instead of costing a request against the daily quota.
struct CategoryListInteractor: CategoryListInteracting {
    func fetchCategories() -> [NewsCategory] {
        NewsCategory.allCases
    }
}

import Foundation

/// The fixed set of categories supported by NewsAPI.
enum NewsCategory: String, CaseIterable, Identifiable, Hashable, Sendable, Decodable {
    case business
    case entertainment
    case general
    case health
    case science
    case sports
    case technology

    var id: String { rawValue }
}

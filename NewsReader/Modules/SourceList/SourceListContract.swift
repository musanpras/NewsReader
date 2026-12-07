import Foundation
import Observation

protocol SourceListInteracting: Sendable {
    /// Returns one page of sources whose name/description match `query`.
    func fetchSources(matching query: String, page: Int, pageSize: Int) async throws -> Page<NewsSource>
    /// Drops cached sources so the next fetch hits the network (pull-to-refresh).
    func invalidateCache() async
}

@MainActor
protocol SourceListRouting {
    func showArticles(for source: NewsSource)
}

@MainActor
protocol SourceListPresenting: AnyObject, Observable {
    var title: String { get }
    var sources: [SourceViewModel] { get }
    var phase: PaginationPhase { get }
    var searchText: String { get set }
    var activeQuery: String { get }

    func onAppear() async
    func refresh() async
    func retry() async
    func didDisplay(_ source: SourceViewModel)
    func didSelect(_ source: SourceViewModel)
}

struct SourceViewModel: Identifiable, Hashable, Sendable {
    let source: NewsSource
    let name: String
    let summary: String?
    let monogram: String
    let metadata: String?

    var id: String { source.id }

    init(source: NewsSource, locale: Locale = .current) {
        self.source = source
        name = source.name
        let description = source.description?.trimmingCharacters(in: .whitespacesAndNewlines)
        summary = description?.isEmpty == false ? description : nil
        monogram = DisplayFormatter.monogram(source.name)
        let parts = [
            DisplayFormatter.countryName(code: source.country, locale: locale),
            DisplayFormatter.languageName(code: source.language, locale: locale),
        ].compactMap(\.self)
        metadata = parts.isEmpty ? nil : parts.joined(separator: " · ")
    }
}

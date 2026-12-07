import SwiftUI

struct ArticleListView<Presenter: ArticleListPresenting>: View {
    @State private var presenter: Presenter

    init(presenter: Presenter) {
        _presenter = State(initialValue: presenter)
    }

    var body: some View {
        content
            .navigationTitle(presenter.title)
            .navigationBarTitleDisplayMode(.inline)
            .searchable(
                text: $presenter.searchText,
                placement: .navigationBarDrawer(displayMode: .always),
                prompt: "Search articles"
            )
            .autocorrectionDisabled()
            .task { await presenter.onAppear() }
    }

    @ViewBuilder
    private var content: some View {
        if presenter.articles.isEmpty {
            switch presenter.phase {
            case .idle, .loading:
                LoadingStateView()
            case .failed(let error):
                ErrorStateView(error: error) { Task { await presenter.retry() } }
            case .loaded where !presenter.activeQuery.isEmpty:
                ContentUnavailableView.search(text: presenter.activeQuery)
            case .loaded:
                ContentUnavailableView(
                    "No Articles",
                    systemImage: "doc.text",
                    description: Text("This source hasn't published any articles recently.")
                )
            }
        } else {
            List {
                ForEach(presenter.articles) { article in
                    Button {
                        presenter.didSelect(article)
                    } label: {
                        ArticleRow(article: article)
                    }
                    .tint(.primary)
                    .onAppear { presenter.didDisplay(article) }
                }

                PaginationFooter(phase: presenter.phase) {
                    Task { await presenter.retry() }
                }
                .listRowBackground(Color.clear)
                .listRowSeparator(.hidden)
            }
            .listStyle(.plain)
            .refreshable { await presenter.refresh() }
        }
    }
}

private struct ArticleRow: View {
    let article: ArticleViewModel

    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            VStack(alignment: .leading, spacing: 6) {
                Text(article.title)
                    .font(.headline)
                    .lineLimit(3)
                if let summary = article.summary {
                    Text(summary)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                }
                Text(metadata)
                    .font(.caption)
                    .foregroundStyle(.tertiary)
                    .lineLimit(1)
            }
            Spacer(minLength: 0)
            if article.imageURL != nil {
                RemoteImage(url: article.imageURL, placeholderSymbol: "photo")
                    .frame(width: 88, height: 88)
                    .clipShape(.rect(cornerRadius: 10, style: .continuous))
                    .accessibilityHidden(true)
            }
        }
        .padding(.vertical, 6)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
    }

    private var metadata: String {
        [article.author, article.publishedText].compactMap(\.self).joined(separator: " · ")
    }
}

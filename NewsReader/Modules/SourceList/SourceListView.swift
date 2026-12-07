import SwiftUI

struct SourceListView<Presenter: SourceListPresenting>: View {
    @State private var presenter: Presenter

    init(presenter: Presenter) {
        _presenter = State(initialValue: presenter)
    }

    var body: some View {
        content
            .navigationTitle(presenter.title)
            .searchable(
                text: $presenter.searchText,
                placement: .navigationBarDrawer(displayMode: .always),
                prompt: "Search sources"
            )
            .autocorrectionDisabled()
            .task { await presenter.onAppear() }
    }

    @ViewBuilder
    private var content: some View {
        if presenter.sources.isEmpty {
            switch presenter.phase {
            case .idle, .loading:
                LoadingStateView()
            case .failed(let error):
                ErrorStateView(error: error) { Task { await presenter.retry() } }
            case .loaded where !presenter.activeQuery.isEmpty:
                ContentUnavailableView.search(text: presenter.activeQuery)
            case .loaded:
                ContentUnavailableView(
                    "No Sources",
                    systemImage: "newspaper",
                    description: Text("There are no sources in this category.")
                )
            }
        } else {
            List {
                ForEach(presenter.sources) { source in
                    Button {
                        presenter.didSelect(source)
                    } label: {
                        SourceRow(source: source)
                    }
                    .tint(.primary)
                    .onAppear { presenter.didDisplay(source) }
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

private struct SourceRow: View {
    let source: SourceViewModel

    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            Text(source.monogram)
                .font(.subheadline.weight(.bold))
                .foregroundStyle(Color.accentColor)
                .frame(width: 44, height: 44)
                .background(Color.accentColor.opacity(0.12), in: .circle)
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 4) {
                Text(source.name)
                    .font(.headline)
                if let summary = source.summary {
                    Text(summary)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                }
                if let metadata = source.metadata {
                    Text(metadata)
                        .font(.caption)
                        .foregroundStyle(.tertiary)
                }
            }
            Spacer(minLength: 0)
        }
        .padding(.vertical, 6)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
        .accessibilityHint("Shows articles from this source")
    }
}

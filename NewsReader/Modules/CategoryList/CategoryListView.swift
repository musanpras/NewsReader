import SwiftUI

struct CategoryListView<Presenter: CategoryListPresenting>: View {
    @State private var presenter: Presenter

    init(presenter: Presenter) {
        _presenter = State(initialValue: presenter)
    }

    var body: some View {
        List(presenter.categories) { category in
            Button {
                presenter.didSelect(category)
            } label: {
                CategoryRow(category: category)
            }
            .tint(.primary)
        }
        .navigationTitle("News")
        .onAppear { presenter.onAppear() }
    }
}

private struct CategoryRow: View {
    let category: CategoryViewModel

    var body: some View {
        HStack(spacing: 14) {
            Image(systemName: category.systemImage)
                .font(.body.weight(.semibold))
                .foregroundStyle(.white)
                .frame(width: 36, height: 36)
                .background(Color.accentColor, in: .rect(cornerRadius: 8, style: .continuous))
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 2) {
                Text(category.title)
                    .font(.body.weight(.medium))
                Text(category.subtitle)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }

            Spacer(minLength: 8)

            Image(systemName: "chevron.right")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(.tertiary)
                .accessibilityHidden(true)
        }
        .padding(.vertical, 4)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
        .accessibilityHint("Shows news sources in this category")
    }
}

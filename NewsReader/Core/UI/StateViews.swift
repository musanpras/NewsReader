import SwiftUI

struct LoadingStateView: View {
    var body: some View {
        ProgressView()
            .controlSize(.large)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .accessibilityLabel("Loading")
    }
}

struct ErrorStateView: View {
    let error: APIError
    let retry: () -> Void

    var body: some View {
        ContentUnavailableView {
            Label(error.title, systemImage: error.systemImage)
        } description: {
            Text(error.message)
        } actions: {
            if error.isRetryable {
                Button("Try Again", action: retry)
                    .buttonStyle(.borderedProminent)
            }
        }
    }
}

/// Footer shown under a paginated list: spinner while loading the next page,
/// inline retry when it fails, nothing otherwise.
struct PaginationFooter: View {
    let phase: PaginationPhase
    let retry: () -> Void

    var body: some View {
        Group {
            switch phase {
            case .loading:
                ProgressView()
                    .accessibilityLabel("Loading more")
            case .failed(let error):
                VStack(spacing: 8) {
                    Text(error.message)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                    if error.isRetryable {
                        Button("Retry", action: retry)
                            .buttonStyle(.bordered)
                    }
                }
            case .idle, .loaded:
                EmptyView()
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 16)
    }
}

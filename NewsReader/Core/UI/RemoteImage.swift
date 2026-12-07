import SwiftUI

/// Cached, cancellable remote image.
///
/// The image is drawn in an overlay so it never influences layout; callers size
/// the view with `frame` or `aspectRatio`. Cached images render synchronously
/// on first frame, so recycled rows don't flash a placeholder.
struct RemoteImage: View {
    private let url: URL?
    private let placeholderSymbol: String
    @State private var image: UIImage?
    @State private var didFail = false

    init(url: URL?, placeholderSymbol: String = "photo") {
        self.url = url
        self.placeholderSymbol = placeholderSymbol
        _image = State(initialValue: url.flatMap { ImagePipeline.shared.cachedImage(for: $0) })
    }

    var body: some View {
        Rectangle()
            .fill(Color(.secondarySystemFill))
            .overlay {
                if let image {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFill()
                        .transition(.opacity)
                } else if url == nil || didFail {
                    Image(systemName: placeholderSymbol)
                        .font(.title2)
                        .foregroundStyle(.tertiary)
                }
            }
            .clipped()
            .task(id: url) { await load() }
    }

    private func load() async {
        guard let url else {
            image = nil
            return
        }
        if let cached = ImagePipeline.shared.cachedImage(for: url) {
            image = cached
            return
        }
        image = nil
        didFail = false
        do {
            let loaded = try await ImagePipeline.shared.image(for: url)
            guard !Task.isCancelled else { return }
            withAnimation(.easeOut(duration: 0.2)) { image = loaded }
        } catch {
            if !Task.isCancelled { didFail = true }
        }
    }
}

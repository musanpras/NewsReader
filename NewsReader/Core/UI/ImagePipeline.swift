import UIKit

/// Thread-safe in-memory image cache. `NSCache` is internally synchronised
/// and evicts automatically under memory pressure.
final class ImageCache: @unchecked Sendable {
    private let storage = NSCache<NSURL, UIImage>()

    init(countLimit: Int = 300, totalCostLimit: Int = 120 * 1024 * 1024) {
        storage.countLimit = countLimit
        storage.totalCostLimit = totalCostLimit
    }

    func image(for url: URL) -> UIImage? {
        storage.object(forKey: url as NSURL)
    }

    func insert(_ image: UIImage, for url: URL) {
        let cost = image.cgImage.map { $0.bytesPerRow * $0.height } ?? 0
        storage.setObject(image, forKey: url as NSURL, cost: cost)
    }
}

/// Downloads, decodes and caches remote images.
///
/// Concurrent requests for the same URL share one download, and images are
/// decoded off the main thread so scrolling stays smooth.
actor ImagePipeline {
    static let shared = ImagePipeline()

    nonisolated let cache: ImageCache
    private let session: URLSession
    private var inFlight: [URL: Task<UIImage, any Error>] = [:]

    init(session: URLSession = .shared, cache: ImageCache = ImageCache()) {
        self.session = session
        self.cache = cache
    }

    nonisolated func cachedImage(for url: URL) -> UIImage? {
        cache.image(for: url)
    }

    func image(for url: URL) async throws -> UIImage {
        if let cached = cache.image(for: url) { return cached }
        if let existing = inFlight[url] { return try await existing.value }

        let session = self.session
        let task = Task<UIImage, any Error> {
            let (data, response) = try await session.data(from: url)
            guard let httpResponse = response as? HTTPURLResponse,
                  (200..<300).contains(httpResponse.statusCode),
                  let image = UIImage(data: data) else {
                throw URLError(.cannotDecodeContentData)
            }
            return await image.byPreparingForDisplay() ?? image
        }
        inFlight[url] = task
        defer { inFlight[url] = nil }

        let image = try await task.value
        cache.insert(image, for: url)
        return image
    }
}

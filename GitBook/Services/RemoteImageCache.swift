import SwiftUI
import UIKit
import ImageIO
import CryptoKit

/// Thread-safe synchronous NSCache front-end so scrolling back over cards renders cached images on Frame 0 (zero flash, zero actor hop).
final class RemoteImageMemoryCache: @unchecked Sendable {
    static let shared = RemoteImageMemoryCache()

    private let cache: NSCache<NSString, UIImage> = {
        let c = NSCache<NSString, UIImage>()
        c.countLimit = 220
        c.totalCostLimit = 110 * 1024 * 1024
        return c
    }()

    func image(forKey key: String) -> UIImage? {
        cache.object(forKey: key as NSString)
    }

    func store(_ image: UIImage, forKey key: String) {
        let cost = Int(image.size.width * image.size.height * 4)
        cache.setObject(image, forKey: key as NSString, cost: cost)
    }

    func removeAll() {
        cache.removeAllObjects()
    }
}

/// Off-main-thread downsampling image loader + Synchronous NSCache + Disk cache for locked 120Hz scrolling.
actor RemoteImageLoader {
    static let shared = RemoteImageLoader()

    private var inFlightTasks: [String: Task<UIImage?, Never>] = [:]
    private let cacheDirectory: URL
    private let session: URLSession

    init() {
        let base = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSTemporaryDirectory())
        let dir = base.appendingPathComponent("GitBookImageCache", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        self.cacheDirectory = dir

        let cfg = URLSessionConfiguration.default
        cfg.timeoutIntervalForRequest = 10
        cfg.timeoutIntervalForResource = 20
        cfg.httpMaximumConnectionsPerHost = 6
        cfg.requestCachePolicy = .returnCacheDataElseLoad
        self.session = URLSession(configuration: cfg)
    }

    nonisolated static func cacheKey(for urlString: String, maxPixelDimension: CGFloat) -> String {
        "\(urlString)#\(Int(maxPixelDimension))"
    }

    nonisolated static func cachedMemoryImageSync(for urlString: String, maxPixelDimension: CGFloat = 720) -> UIImage? {
        RemoteImageMemoryCache.shared.image(forKey: cacheKey(for: urlString, maxPixelDimension: maxPixelDimension))
    }

    nonisolated static func firstCachedMemoryImageSync(from candidates: [String], maxPixelDimension: CGFloat = 720) -> UIImage? {
        for url in candidates where !url.isEmpty {
            if let hit = cachedMemoryImageSync(for: url, maxPixelDimension: maxPixelDimension) {
                return hit
            }
        }
        return nil
    }

    func clearAll() {
        RemoteImageMemoryCache.shared.removeAll()
        inFlightTasks.values.forEach { $0.cancel() }
        inFlightTasks.removeAll()
        try? FileManager.default.removeItem(at: cacheDirectory)
        try? FileManager.default.createDirectory(at: cacheDirectory, withIntermediateDirectories: true)
    }

    func loadImage(from urlString: String, maxPixelDimension: CGFloat = 720) async -> UIImage? {
        guard let url = URL(string: urlString),
              let scheme = url.scheme?.lowercased(),
              scheme == "https" else {
            return nil
        }

        let key = Self.cacheKey(for: urlString, maxPixelDimension: maxPixelDimension)
        if let hit = RemoteImageMemoryCache.shared.image(forKey: key) {
            return hit
        }

        if let existing = inFlightTasks[key] {
            return await existing.value
        }

        let diskURL = diskFileURL(for: key)
        let sessionRef = session
        // Decode & downsample strictly on detached utility thread to keep main scroll runloop 100% stutter-free!
        let task = Task.detached(priority: .utility) { () -> UIImage? in
            if let diskData = try? Data(contentsOf: diskURL),
               diskData.count >= 64,
               let decoded = Self.downsample(data: diskData, maxDimension: maxPixelDimension) {
                return decoded
            }

            var req = URLRequest(url: url)
            req.timeoutInterval = 10
            req.cachePolicy = .returnCacheDataElseLoad
            req.setValue("GitBook-iOS-Discovery/1.3", forHTTPHeaderField: "User-Agent")
            req.setValue("image/webp,image/png,image/jpeg,image/gif,*/*;q=0.8", forHTTPHeaderField: "Accept")

            guard let (data, resp) = try? await sessionRef.data(for: req),
                  let http = resp as? HTTPURLResponse,
                  (200...299).contains(http.statusCode),
                  data.count >= 64,
                  data.count <= 10 * 1024 * 1024,
                  let decoded = Self.downsample(data: data, maxDimension: maxPixelDimension) else {
                return nil
            }

            try? data.write(to: diskURL, options: .atomic)
            return decoded
        }

        inFlightTasks[key] = task
        let result = await task.value
        inFlightTasks.removeValue(forKey: key)

        if let img = result {
            RemoteImageMemoryCache.shared.store(img, forKey: key)
        }
        return result
    }

    func loadFirstAvailableImage(from candidates: [String], maxPixelDimension: CGFloat = 720) async -> UIImage? {
        for candidate in candidates where !candidate.isEmpty {
            if Task.isCancelled { return nil }
            if let image = await loadImage(from: candidate, maxPixelDimension: maxPixelDimension) {
                return image
            }
        }
        return nil
    }

    private func diskFileURL(for key: String) -> URL {
        let digest = SHA256.hash(data: Data(key.utf8))
        let hex = digest.map { String(format: "%02x", $0) }.joined()
        return cacheDirectory.appendingPathComponent(hex + ".img")
    }

    nonisolated private static func downsample(data: Data, maxDimension: CGFloat) -> UIImage? {
        let sourceOpts: [CFString: Any] = [kCGImageSourceShouldCache: false]
        guard let src = CGImageSourceCreateWithData(data as CFData, sourceOpts as CFDictionary) else {
            return nil
        }
        let thumbOpts: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceShouldCacheImmediately: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: max(128, Int(maxDimension))
        ]
        guard let cgImg = CGImageSourceCreateThumbnailAtIndex(src, 0, thumbOpts as CFDictionary) else {
            return nil
        }
        guard cgImg.width >= 8 && cgImg.height >= 8 else {
            return nil
        }
        return UIImage(cgImage: cgImg)
    }
}

/// Drop-in cached remote image view with Frame-0 synchronous memory cache hits (zero scroll flash).
struct CachedRemoteImageView<Placeholder: View>: View {
    let candidateURLs: [String]
    let maxDimension: CGFloat
    let contentMode: ContentMode
    @ViewBuilder let placeholder: () -> Placeholder

    @State private var loadedImage: UIImage?

    init(
        urlString: String?,
        fallbackURLString: String? = nil,
        maxDimension: CGFloat = 480,
        contentMode: ContentMode = .fill,
        @ViewBuilder placeholder: @escaping () -> Placeholder
    ) {
        var list: [String] = []
        if let primary = urlString, !primary.isEmpty { list.append(primary) }
        if let fallback = fallbackURLString, !fallback.isEmpty, fallback != urlString { list.append(fallback) }
        self.candidateURLs = list
        self.maxDimension = maxDimension
        self.contentMode = contentMode
        self.placeholder = placeholder
        _loadedImage = State(initialValue: RemoteImageLoader.firstCachedMemoryImageSync(from: list, maxPixelDimension: maxDimension))
    }

    init(
        candidateURLs: [String],
        maxDimension: CGFloat = 480,
        contentMode: ContentMode = .fill,
        @ViewBuilder placeholder: @escaping () -> Placeholder
    ) {
        self.candidateURLs = candidateURLs
        self.maxDimension = maxDimension
        self.contentMode = contentMode
        self.placeholder = placeholder
        _loadedImage = State(initialValue: RemoteImageLoader.firstCachedMemoryImageSync(from: candidateURLs, maxPixelDimension: maxDimension))
    }

    private var taskKey: String {
        candidateURLs.joined(separator: "|") + "#\(Int(maxDimension))"
    }

    var body: some View {
        let displayImage = loadedImage ?? RemoteImageLoader.firstCachedMemoryImageSync(from: candidateURLs, maxPixelDimension: maxDimension)
        Group {
            if let img = displayImage {
                Image(uiImage: img)
                    .resizable()
                    .aspectRatio(contentMode: contentMode)
            } else {
                placeholder()
            }
        }
        .task(id: taskKey) {
            guard !candidateURLs.isEmpty else {
                loadedImage = nil
                return
            }
            if let syncHit = RemoteImageLoader.firstCachedMemoryImageSync(from: candidateURLs, maxPixelDimension: maxDimension) {
                loadedImage = syncHit
                return
            }
            let image = await RemoteImageLoader.shared.loadFirstAvailableImage(
                from: candidateURLs,
                maxPixelDimension: maxDimension
            )
            if !Task.isCancelled {
                loadedImage = image
            }
        }
    }
}

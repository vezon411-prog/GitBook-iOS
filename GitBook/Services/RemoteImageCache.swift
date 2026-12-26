import SwiftUI
import UIKit
import ImageIO
import CryptoKit

/// Off-main-thread downsampling image loader + NSCache + Disk cache to eliminate main-thread decode jank.
actor RemoteImageLoader {
    static let shared = RemoteImageLoader()

    private let memoryCache: NSCache<NSString, UIImage> = {
        let c = NSCache<NSString, UIImage>()
        c.countLimit = 180
        c.totalCostLimit = 96 * 1024 * 1024
        return c
    }()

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
        cfg.timeoutIntervalForRequest = 12
        cfg.timeoutIntervalForResource = 25
        cfg.httpMaximumConnectionsPerHost = 6
        cfg.requestCachePolicy = .returnCacheDataElseLoad
        self.session = URLSession(configuration: cfg)
    }

    func cachedMemoryImage(for urlString: String, maxPixelDimension: CGFloat = 720) -> UIImage? {
        memoryCache.object(forKey: "\(urlString)#\(Int(maxPixelDimension))" as NSString)
    }

    func clearAll() {
        memoryCache.removeAllObjects()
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

        let cacheKey = "\(urlString)#\(Int(maxPixelDimension))"
        if let hit = memoryCache.object(forKey: cacheKey as NSString) {
            return hit
        }

        if let existing = inFlightTasks[cacheKey] {
            return await existing.value
        }

        let diskURL = diskFileURL(for: cacheKey)
        let sessionRef = session
        let task = Task<UIImage?, Never> {
            if let diskData = try? Data(contentsOf: diskURL),
               diskData.count >= 64,
               let decoded = Self.downsample(data: diskData, maxDimension: maxPixelDimension) {
                return decoded
            }

            var req = URLRequest(url: url)
            req.timeoutInterval = 12
            req.cachePolicy = .returnCacheDataElseLoad
            req.setValue("GitBook-iOS-Discovery/1.1", forHTTPHeaderField: "User-Agent")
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

        inFlightTasks[cacheKey] = task
        let result = await task.value
        inFlightTasks.removeValue(forKey: cacheKey)

        if let img = result {
            let cost = Int(img.size.width * img.size.height * 4)
            memoryCache.setObject(img, forKey: cacheKey as NSString, cost: cost)
        }
        return result
    }

    /// Tries candidate URLs in priority order and returns the first image that downloads & decodes cleanly.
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
        // Reject degenerate 1x1 tracking pixels / invisible badges
        guard cgImg.width >= 8 && cgImg.height >= 8 else {
            return nil
        }
        return UIImage(cgImage: cgImg)
    }
}

/// Drop-in cached remote image view supporting ordered fallback URLs & configurable contentMode.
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
    }

    private var taskKey: String {
        candidateURLs.joined(separator: "|") + "#\(Int(maxDimension))"
    }

    var body: some View {
        Group {
            if let img = loadedImage {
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

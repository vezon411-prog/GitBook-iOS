import SwiftUI
import UIKit
import ImageIO
import CryptoKit

/// Off-main-thread downsampling image loader + NSCache + Disk cache to eliminate main-thread decode jank.
actor RemoteImageLoader {
    static let shared = RemoteImageLoader()

    private let memoryCache: NSCache<NSString, UIImage> = {
        let c = NSCache<NSString, UIImage>()
        c.countLimit = 140
        c.totalCostLimit = 64 * 1024 * 1024
        return c
    }()

    private var inFlightTasks: [String: Task<UIImage?, Never>] = [:]
    private let cacheDirectory: URL

    init() {
        let base = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSTemporaryDirectory())
        let dir = base.appendingPathComponent("GitBookImageCache", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        self.cacheDirectory = dir
    }

    func cachedMemoryImage(for urlString: String) -> UIImage? {
        memoryCache.object(forKey: urlString as NSString)
    }

    func clearAll() {
        memoryCache.removeAllObjects()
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
        let task = Task<UIImage?, Never> {
            if let diskData = try? Data(contentsOf: diskURL),
               let decoded = Self.downsample(data: diskData, maxDimension: maxPixelDimension) {
                return decoded
            }

            var req = URLRequest(url: url)
            req.timeoutInterval = 12
            req.cachePolicy = .returnCacheDataElseLoad

            guard let (data, resp) = try? await URLSession.shared.data(for: req),
                  let http = resp as? HTTPURLResponse,
                  (200...299).contains(http.statusCode),
                  data.count <= 8 * 1024 * 1024,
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
        return UIImage(cgImage: cgImg)
    }
}

/// Drop-in cached remote image view with smooth placeholder fallback.
struct CachedRemoteImageView<Placeholder: View>: View {
    let urlString: String?
    let maxDimension: CGFloat
    @ViewBuilder let placeholder: () -> Placeholder

    @State private var loadedImage: UIImage?

    init(
        urlString: String?,
        maxDimension: CGFloat = 480,
        @ViewBuilder placeholder: @escaping () -> Placeholder
    ) {
        self.urlString = urlString
        self.maxDimension = maxDimension
        self.placeholder = placeholder
    }

    var body: some View {
        Group {
            if let img = loadedImage {
                Image(uiImage: img)
                    .resizable()
                    .scaledToFill()
            } else {
                placeholder()
            }
        }
        .task(id: urlString) {
            guard let urlString, !urlString.isEmpty else {
                loadedImage = nil
                return
            }
            loadedImage = await RemoteImageLoader.shared.loadImage(from: urlString, maxPixelDimension: maxDimension)
        }
    }
}

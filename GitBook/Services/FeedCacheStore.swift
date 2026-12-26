import Foundation
import CryptoKit

struct FeedSnapshot: Codable, Sendable {
    let items: [RepoProject]
    let seed: UInt64
    let planIndex: Int
    let nextPage: Int
    let hasMore: Bool
    let savedAt: Date
}

/// Disk cache of the latest feed pages so a cold launch shows content instantly (even offline).
actor FeedCacheStore {
    static let shared = FeedCacheStore()

    private let directory: URL

    init() {
        let base = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSTemporaryDirectory())
        let dir = base.appendingPathComponent("GitBookFeedCache", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        directory = dir
    }

    func load(_ key: String) -> FeedSnapshot? {
        guard let data = try? Data(contentsOf: fileURL(for: key)) else { return nil }
        return try? JSONDecoder().decode(FeedSnapshot.self, from: data)
    }

    func save(_ snapshot: FeedSnapshot, for key: String) {
        guard let data = try? JSONEncoder().encode(snapshot) else { return }
        try? data.write(to: fileURL(for: key), options: .atomic)
    }

    func clearAll() {
        try? FileManager.default.removeItem(at: directory)
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    }

    private func fileURL(for key: String) -> URL {
        let digest = SHA256.hash(data: Data(key.utf8))
        let hex = digest.map { String(format: "%02x", $0) }.joined()
        return directory.appendingPathComponent(hex + ".json")
    }
}

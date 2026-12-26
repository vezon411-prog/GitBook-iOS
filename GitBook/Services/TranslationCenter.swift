import SwiftUI
import Combine
import CryptoKit
#if canImport(Translation)
import Translation
#endif

// MARK: - Markdown-Preserving Translation Splitter (Keeps Code Blocks, Inline Code & Images 100% Intact)

enum MarkdownSegment: Equatable, Sendable {
    case passthrough(String)
    case translatable(prefix: String, body: String)
}

enum MarkdownTranslationSplitter {
    private static let orderedPrefixRegex = try? NSRegularExpression(pattern: #"^(\s*\d+\.\s+)(.+)$"#, options: [])
    private static let inlineCodeRegex = try? NSRegularExpression(pattern: #"`[^`\n]+`"#, options: [])

    static func split(_ markdown: String) -> [MarkdownSegment] {
        let lines = markdown.components(separatedBy: .newlines)
        var segments: [MarkdownSegment] = []
        var inCodeBlock = false

        for line in lines {
            let trimmed = line.trimmingCharacters(in: .whitespaces)

            if trimmed.hasPrefix("```") || trimmed.hasPrefix("~~~") {
                inCodeBlock.toggle()
                segments.append(.passthrough(line))
                continue
            }
            if inCodeBlock || trimmed.isEmpty {
                segments.append(.passthrough(line))
                continue
            }
            // Preserve pure HTML tags/comments, horizontal rules, markdown/HTML images, pure URLs, and table separators
            if trimmed == "---" || trimmed == "***" || trimmed == "___"
                || (trimmed.hasPrefix("<!--") && trimmed.hasSuffix("-->"))
                || trimmed.hasPrefix("![")
                || trimmed.lowercased().hasPrefix("<img")
                || trimmed.lowercased().hasPrefix("<p ")
                || trimmed.lowercased().hasPrefix("</")
                || trimmed.lowercased().hasPrefix("<div")
                || trimmed.lowercased().hasPrefix("<a ")
                || trimmed.hasPrefix("http://")
                || trimmed.hasPrefix("https://")
                || trimmed.allSatisfy({ $0 == "|" || $0 == "-" || $0 == ":" || $0 == " " }) {
                segments.append(.passthrough(line))
                continue
            }

            let leadingSpaces = String(line.prefix(while: { $0 == " " || $0 == "\t" }))
            let rest = String(line.dropFirst(leadingSpaces.count))

            let prefix: String
            let body: String
            if rest.hasPrefix("#### ") {
                prefix = leadingSpaces + "#### "
                body = String(rest.dropFirst(5))
            } else if rest.hasPrefix("### ") {
                prefix = leadingSpaces + "### "
                body = String(rest.dropFirst(4))
            } else if rest.hasPrefix("## ") {
                prefix = leadingSpaces + "## "
                body = String(rest.dropFirst(3))
            } else if rest.hasPrefix("# ") {
                prefix = leadingSpaces + "# "
                body = String(rest.dropFirst(2))
            } else if rest.hasPrefix("> ") {
                prefix = leadingSpaces + "> "
                body = String(rest.dropFirst(2))
            } else if rest.hasPrefix("- ") || rest.hasPrefix("* ") || rest.hasPrefix("+ ") {
                prefix = leadingSpaces + String(rest.prefix(2))
                body = String(rest.dropFirst(2))
            } else if let ordered = matchOrderedPrefix(line) {
                prefix = ordered.prefix
                body = ordered.body
            } else {
                prefix = leadingSpaces
                body = rest
            }

            let cleanCheck = body.trimmingCharacters(in: .whitespacesAndNewlines)
            if cleanCheck.count < 3 || GBTextHeuristics.containsCJK(cleanCheck) || !GBTextHeuristics.isMostlyLatin(cleanCheck) {
                segments.append(.passthrough(line))
            } else {
                segments.append(.translatable(prefix: prefix, body: body))
            }
        }
        return segments
    }

    private static func matchOrderedPrefix(_ line: String) -> (prefix: String, body: String)? {
        guard let regex = orderedPrefixRegex else { return nil }
        let ns = line as NSString
        guard let match = regex.firstMatch(in: line, options: [], range: NSRange(location: 0, length: ns.length)),
              match.numberOfRanges >= 3 else { return nil }
        return (ns.substring(with: match.range(at: 1)), ns.substring(with: match.range(at: 2)))
    }

    /// Protects inline code spans `` `code` `` with placeholders so translators never corrupt identifiers or CLI flags.
    static func maskInlineCode(_ text: String) -> (masked: String, spans: [String]) {
        guard let regex = inlineCodeRegex else { return (text, []) }
        let ns = text as NSString
        let matches = regex.matches(in: text, options: [], range: NSRange(location: 0, length: ns.length))
        guard !matches.isEmpty else { return (text, []) }

        var spans: [String] = []
        var result = ""
        var cursor = 0
        for (idx, m) in matches.enumerated() {
            if m.range.location > cursor {
                result += ns.substring(with: NSRange(location: cursor, length: m.range.location - cursor))
            }
            let code = ns.substring(with: m.range)
            spans.append(code)
            result += "[[C\(idx)]]"
            cursor = m.range.location + m.range.length
        }
        if cursor < ns.length {
            result += ns.substring(from: cursor)
        }
        return (result, spans)
    }

    static func unmaskInlineCode(_ text: String, spans: [String]) -> String {
        guard !spans.isEmpty else { return text }
        var out = text
        for (idx, code) in spans.enumerated() {
            out = out.replacingOccurrences(of: "[[C\(idx)]]", with: code)
            out = out.replacingOccurrences(of: "[[ C\(idx) ]]", with: code)
            out = out.replacingOccurrences(of: "【【C\(idx)】】", with: code)
        }
        return out
    }
}

// MARK: - Built-In Multi-Engine Cloud Translator (Works Out-of-the-Box on iOS 16/17/18/26+ & Simulator, Zero API Key)

enum TranslationServiceError: LocalizedError {
    case unavailable
    case emptyInput

    var errorDescription: String? {
        switch self {
        case .unavailable: return "内置翻译服务暂不可达，请检查网络连接后重试"
        case .emptyInput: return "没有可翻译的文本内容"
        }
    }
}

actor BuiltInTranslatorService {
    static let shared = BuiltInTranslatorService()

    private let session: URLSession
    private let readmeCacheDir: URL
    private var readmeMemoryCache: [String: String] = [:]
    private static let batchDelimiter = "§0§"

    init() {
        let cfg = URLSessionConfiguration.default
        cfg.timeoutIntervalForRequest = 10
        cfg.timeoutIntervalForResource = 20
        cfg.httpMaximumConnectionsPerHost = 4
        self.session = URLSession(configuration: cfg)

        let base = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSTemporaryDirectory())
        let dir = base.appendingPathComponent("GitBookReadmeTrans_v1", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        self.readmeCacheDir = dir
    }

    /// Translates up to 10 texts in a single HTTP request (GTX primary -> per-item GTX/MyMemory automatic fallback).
    func translateBatchToChinese(_ texts: [String]) async -> [String?] {
        guard !texts.isEmpty else { return [] }
        if texts.count == 1 {
            let single = await translateSingle(texts[0], sourceLang: "auto", targetLang: "zh-CN")
            return [single]
        }

        let sanitized = texts.map { $0.replacingOccurrences(of: Self.batchDelimiter, with: " ") }
        let joined = sanitized.joined(separator: "\n\(Self.batchDelimiter)\n")
        if let batchRaw = await translateViaGTX(joined, sourceLang: "auto", targetLang: "zh-CN") {
            let parts = batchRaw.components(separatedBy: Self.batchDelimiter)
            if parts.count == texts.count {
                return parts.map {
                    let trimmed = $0.trimmingCharacters(in: .whitespacesAndNewlines)
                    return trimmed.isEmpty ? nil : trimmed
                }
            }
        }

        // Resilient per-item fallback (automatically switches to MyMemory if GTX is unreachable)
        var results = Array<String?>(repeating: nil, count: texts.count)
        for (idx, item) in texts.enumerated() {
            if Task.isCancelled { break }
            results[idx] = await translateSingle(item, sourceLang: "auto", targetLang: "zh-CN")
        }
        return results
    }

    func translateSingle(_ text: String, sourceLang: String = "auto", targetLang: String = "zh-CN") async -> String? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }

        if let gtx = await translateViaGTX(trimmed, sourceLang: sourceLang, targetLang: targetLang), !gtx.isEmpty {
            return gtx
        }
        if let mm = await translateViaMyMemory(trimmed, sourceLang: sourceLang == "auto" ? "en" : sourceLang, targetLang: targetLang), !mm.isEmpty {
            return mm
        }
        return nil
    }

    /// Translates a Chinese search query into concise English keywords for higher GitHub Search recall.
    func translateChineseQueryToEnglish(_ chineseQuery: String) async -> String? {
        let trimmed = chineseQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, GBTextHeuristics.containsCJK(trimmed) else { return nil }
        guard let result = await translateSingle(trimmed, sourceLang: "zh-CN", targetLang: "en") else { return nil }
        let cleaned = result.trimmingCharacters(in: CharacterSet.whitespacesAndNewlines.union(.punctuationCharacters))
        return cleaned.isEmpty ? nil : cleaned
    }

    /// Translates an entire Markdown README into Simplified Chinese while preserving code blocks, images & inline code.
    func translateMarkdownDocument(repoID: String, markdown: String) async throws -> String {
        let trimmed = markdown.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { throw TranslationServiceError.emptyInput }

        let cacheKey = readmeCacheKey(repoID: repoID, markdown: markdown)
        if let hit = readmeMemoryCache[cacheKey] {
            return hit
        }
        let diskURL = readmeCacheDir.appendingPathComponent(cacheKey + ".md")
        if let diskData = try? Data(contentsOf: diskURL),
           let cached = String(data: diskData, encoding: .utf8),
           !cached.isEmpty {
            readmeMemoryCache[cacheKey] = cached
            return cached
        }

        let segments = MarkdownTranslationSplitter.split(markdown)
        var translatableEntries: [(segIndex: Int, prefix: String, masked: String, spans: [String])] = []
        for (idx, seg) in segments.enumerated() {
            if case .translatable(let prefix, let body) = seg {
                let (masked, spans) = MarkdownTranslationSplitter.maskInlineCode(body)
                translatableEntries.append((idx, prefix, masked, spans))
                if translatableEntries.count >= 140 { break }
            }
        }

        guard !translatableEntries.isEmpty else {
            return markdown
        }

        // Chunk translatable lines (~1,400 chars or 10 segments per batch)
        var chunks: [[(segIndex: Int, prefix: String, masked: String, spans: [String])]] = []
        var current: [(segIndex: Int, prefix: String, masked: String, spans: [String])] = []
        var currentLen = 0
        for entry in translatableEntries {
            if !current.isEmpty && (current.count >= 10 || currentLen + entry.masked.count > 1_400) {
                chunks.append(current)
                current = []
                currentLen = 0
            }
            current.append(entry)
            currentLen += entry.masked.count + 8
        }
        if !current.isEmpty { chunks.append(current) }

        var translatedByIndex: [Int: String] = [:]
        var anySucceeded = false

        for chunk in chunks {
            if Task.isCancelled { throw CancellationError() }
            let inputs = chunk.map(\.masked)
            let outputs = await translateBatchToChinese(inputs)
            for (offset, entry) in chunk.enumerated() {
                if offset < outputs.count, let zh = outputs[offset], !zh.isEmpty {
                    let restored = MarkdownTranslationSplitter.unmaskInlineCode(zh, spans: entry.spans)
                    translatedByIndex[entry.segIndex] = entry.prefix + restored
                    anySucceeded = true
                }
            }
        }

        guard anySucceeded else {
            throw TranslationServiceError.unavailable
        }

        var outputLines: [String] = []
        outputLines.reserveCapacity(segments.count)
        for (idx, seg) in segments.enumerated() {
            if let translated = translatedByIndex[idx] {
                outputLines.append(translated)
            } else {
                switch seg {
                case .passthrough(let raw): outputLines.append(raw)
                case .translatable(let prefix, let body): outputLines.append(prefix + body)
                }
            }
        }

        let finalMarkdown = outputLines.joined(separator: "\n")
        readmeMemoryCache[cacheKey] = finalMarkdown
        if let data = finalMarkdown.data(using: .utf8) {
            try? data.write(to: diskURL, options: .atomic)
        }
        return finalMarkdown
    }

    func clearReadmeCache() {
        readmeMemoryCache.removeAll()
        try? FileManager.default.removeItem(at: readmeCacheDir)
        try? FileManager.default.createDirectory(at: readmeCacheDir, withIntermediateDirectories: true)
    }

    private func readmeCacheKey(repoID: String, markdown: String) -> String {
        let digest = SHA256.hash(data: Data("\(repoID)#\(markdown.count)#\(markdown.prefix(256))".utf8))
        return digest.map { String(format: "%02x", $0) }.joined()
    }

    // MARK: - Provider 1: Google GTX Free HTTPS Endpoint (POST)

    private func translateViaGTX(_ text: String, sourceLang: String, targetLang: String) async -> String? {
        guard var comps = URLComponents(string: "https://translate.googleapis.com/translate_a/single") else { return nil }
        comps.queryItems = [
            URLQueryItem(name: "client", value: "gtx"),
            URLQueryItem(name: "sl", value: sourceLang),
            URLQueryItem(name: "tl", value: targetLang),
            URLQueryItem(name: "dt", value: "t")
        ]
        guard let url = comps.url else { return nil }

        var allowed = CharacterSet.urlQueryAllowed
        allowed.remove(charactersIn: "+&=")
        guard let encoded = text.addingPercentEncoding(withAllowedCharacters: allowed),
              let bodyData = ("q=" + encoded).data(using: .utf8) else { return nil }

        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.timeoutInterval = 9
        req.httpBody = bodyData
        req.setValue("application/x-www-form-urlencoded; charset=utf-8", forHTTPHeaderField: "Content-Type")
        req.setValue("Mozilla/5.0 (iPhone; CPU iPhone OS 18_0 like Mac OS X) AppleWebKit/605.1.15", forHTTPHeaderField: "User-Agent")

        guard let (data, resp) = try? await session.data(for: req),
              let http = resp as? HTTPURLResponse,
              (200...299).contains(http.statusCode),
              let json = try? JSONSerialization.jsonObject(with: data) as? [Any],
              let sentences = json.first as? [Any] else {
            return nil
        }

        var combined = ""
        for entry in sentences {
            if let pair = entry as? [Any], let chunk = pair.first as? String {
                combined.append(chunk)
            }
        }
        let cleaned = combined.trimmingCharacters(in: .whitespacesAndNewlines)
        return cleaned.isEmpty ? nil : cleaned
    }

    // MARK: - Provider 2: MyMemory Free HTTPS Fallback (Globally Reachable Without Google Dependency)

    private struct MyMemoryResponse: Decodable {
        struct ResponseData: Decodable {
            let translatedText: String?
        }
        let responseData: ResponseData?
        let responseStatus: Int?
    }

    private func translateViaMyMemory(_ text: String, sourceLang: String, targetLang: String) async -> String? {
        let capped = String(text.prefix(460))
        guard var comps = URLComponents(string: "https://api.mymemory.translated.net/get") else { return nil }
        comps.queryItems = [
            URLQueryItem(name: "q", value: capped),
            URLQueryItem(name: "langpair", value: "\(sourceLang)|\(targetLang)")
        ]
        guard let url = comps.url else { return nil }

        var req = URLRequest(url: url)
        req.timeoutInterval = 9
        req.setValue("GitBook-iOS-Discovery/1.2", forHTTPHeaderField: "User-Agent")

        guard let (data, resp) = try? await session.data(for: req),
              let http = resp as? HTTPURLResponse,
              (200...299).contains(http.statusCode),
              let decoded = try? JSONDecoder().decode(MyMemoryResponse.self, from: data),
              let translated = decoded.responseData?.translatedText?.trimmingCharacters(in: .whitespacesAndNewlines),
              !translated.isEmpty,
              !translated.uppercased().contains("MYMEMORY WARNING") else {
            return nil
        }
        return GBHTMLText.decodeEntities(translated)
    }
}

// MARK: - TranslationCenter (App-Wide Auto-Translation Coordinator)

struct TranslationJob: Sendable, Hashable {
    let id: String
    let text: String
}

/// App-wide built-in Chinese translation engine:
/// Works immediately on all iOS 16–26+ devices & Simulator via BuiltInTranslatorService (GTX + MyMemory fallback),
/// with optional Apple iOS 18+ on-device TranslationSession offline backup and persistent disk cache.
@MainActor
final class TranslationCenter: ObservableObject {
    @Published private(set) var translations: [String: String] = [:]
    @Published var isAutoTranslateEnabled: Bool {
        didSet {
            UserDefaults.standard.set(isAutoTranslateEnabled, forKey: Self.enabledDefaultsKey)
            if isAutoTranslateEnabled {
                statusMessage = nil
                scheduleBatchDrain()
            }
        }
    }
    @Published private(set) var isTranslating: Bool = false
    @Published private(set) var runTicket: Int = 0
    @Published private(set) var statusMessage: String?

    /// Built-in cloud translator is supported on ALL iOS 16+ devices & Simulator out of the box.
    let isSupported: Bool = true
    let isOnDeviceFallbackSupported: Bool

    private var pending: [TranslationJob] = []
    private var queuedIDs: Set<String> = []
    private var attemptedIDs: Set<String> = []
    private var onDevicePending: [TranslationJob] = []
    private var isDrainingCloud = false
    private var isRunningOnDevice = false
    private var onDeviceDisabled = false
    private var debounceTask: Task<Void, Never>?
    private var saveTask: Task<Void, Never>?
    private let storageURL: URL
    private static let enabledDefaultsKey = "gb_auto_translate_enabled_v2"

    init() {
        var onDevice = false
        #if canImport(Translation)
        if #available(iOS 18.0, *) {
            onDevice = true
        }
        #endif
        #if targetEnvironment(simulator)
        onDevice = false
        #endif
        let args = ProcessInfo.processInfo.arguments
        let testing = args.contains("--uitesting-reset") || args.contains("--uitesting")
        self.isOnDeviceFallbackSupported = onDevice && !testing
        self.isAutoTranslateEnabled = (UserDefaults.standard.object(forKey: Self.enabledDefaultsKey) as? Bool) ?? true

        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        try? FileManager.default.createDirectory(at: base, withIntermediateDirectories: true)
        self.storageURL = base.appendingPathComponent("gitbook_translations_v2.json")

        if args.contains("--uitesting-reset") {
            try? FileManager.default.removeItem(at: storageURL)
        } else {
            loadFromDisk()
        }
    }

    var cachedTranslationCount: Int {
        translations.count
    }

    // MARK: - Display

    func displayHeadline(for project: RepoProject) -> String {
        if project.hasChineseEditorial { return project.chineseHeadline }
        if isAutoTranslateEnabled, let zh = translations[project.id], !zh.isEmpty { return zh }
        return project.chineseHeadline
    }

    func translatedDescription(for project: RepoProject) -> String? {
        guard !project.hasChineseEditorial else { return nil }
        return translations[project.id]
    }

    func translation(forKey key: String) -> String? {
        translations[key]
    }

    // MARK: - Queue & Priority Immediate Translation

    func request(_ project: RepoProject) {
        guard !project.hasChineseEditorial else { return }
        let source = project.englishDescription.isEmpty ? project.chineseHeadline : project.englishDescription
        enqueue(key: project.id, text: source)
    }

    func requestBatch(_ projects: [RepoProject]) {
        for proj in projects {
            request(proj)
        }
    }

    func requestText(key: String, text: String) {
        enqueue(key: key, text: text)
    }

    /// Priority one-shot translation (used on ProjectDetailView or manual "翻译" taps).
    @discardableResult
    func translateNow(_ project: RepoProject) async -> String? {
        guard !project.hasChineseEditorial else { return project.chineseHeadline }
        if let existing = translations[project.id], !existing.isEmpty { return existing }
        let source = project.englishDescription.isEmpty ? project.chineseHeadline : project.englishDescription
        return await translateTextNow(key: project.id, text: source)
    }

    @discardableResult
    func translateTextNow(key: String, text rawText: String) async -> String? {
        if let existing = translations[key], !existing.isEmpty { return existing }
        let text = String(rawText.trimmingCharacters(in: .whitespacesAndNewlines).prefix(800))
        guard text.count >= 4, !GBTextHeuristics.containsCJK(text) else { return nil }
        guard let zh = await BuiltInTranslatorService.shared.translateSingle(text), !zh.isEmpty else {
            return nil
        }
        var merged = translations
        merged[key] = zh
        translations = merged
        attemptedIDs.insert(key)
        queuedIDs.remove(key)
        scheduleSave()
        return zh
    }

    func translateReadme(repoID: String, markdown: String) async throws -> String {
        try await BuiltInTranslatorService.shared.translateMarkdownDocument(repoID: repoID, markdown: markdown)
    }

    private func enqueue(key: String, text rawText: String) {
        guard isAutoTranslateEnabled else { return }
        guard translations[key] == nil, !queuedIDs.contains(key), !attemptedIDs.contains(key) else { return }
        let text = String(rawText.trimmingCharacters(in: .whitespacesAndNewlines).prefix(550))
        guard text.count >= 4, !GBTextHeuristics.containsCJK(text), GBTextHeuristics.isMostlyLatin(text) else { return }
        queuedIDs.insert(key)
        pending.append(TranslationJob(id: key, text: text))
        scheduleBatchDrain()
    }

    private func scheduleBatchDrain() {
        guard isAutoTranslateEnabled, !pending.isEmpty else { return }
        if isDrainingCloud { return }
        debounceTask?.cancel()
        debounceTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 120_000_000)
            guard let self, !Task.isCancelled else { return }
            await self.drainCloudQueue()
        }
    }

    private func drainCloudQueue() async {
        guard !isDrainingCloud else { return }
        isDrainingCloud = true
        isTranslating = true
        defer {
            isDrainingCloud = false
            isTranslating = !pending.isEmpty
        }

        while isAutoTranslateEnabled && !pending.isEmpty {
            let batchCount = min(8, pending.count)
            let batch = Array(pending.prefix(batchCount))
            pending.removeFirst(batchCount)

            let texts = batch.map(\.text)
            let results = await BuiltInTranslatorService.shared.translateBatchToChinese(texts)

            var merged = translations
            var failedJobs: [TranslationJob] = []
            var didUpdate = false

            for (idx, job) in batch.enumerated() {
                queuedIDs.remove(job.id)
                if idx < results.count, let zh = results[idx], !zh.isEmpty {
                    merged[job.id] = zh
                    attemptedIDs.insert(job.id)
                    didUpdate = true
                } else {
                    failedJobs.append(job)
                }
            }

            if didUpdate {
                translations = merged
                statusMessage = nil
                scheduleSave()
            }

            if !failedJobs.isEmpty {
                if isOnDeviceFallbackSupported && !onDeviceDisabled {
                    onDevicePending.append(contentsOf: failedJobs)
                    kickOnDevice()
                } else {
                    for job in failedJobs {
                        attemptedIDs.insert(job.id)
                    }
                }
            }
        }
    }

    // MARK: - Optional iOS 18+ Apple On-Device Offline Fallback Hooks

    private func kickOnDevice() {
        guard isOnDeviceFallbackSupported, isAutoTranslateEnabled, !onDeviceDisabled, !isRunningOnDevice, !onDevicePending.isEmpty else { return }
        isRunningOnDevice = true
        runTicket &+= 1
    }

    func nextBatch(maxCount: Int = 10) -> [TranslationJob] {
        guard !onDeviceDisabled, isAutoTranslateEnabled else { return [] }
        let batch = Array(onDevicePending.prefix(maxCount))
        onDevicePending.removeFirst(batch.count)
        return batch
    }

    func complete(_ results: [String: String], attempted: [TranslationJob]) {
        for job in attempted {
            attemptedIDs.insert(job.id)
        }
        guard !results.isEmpty else { return }
        var merged = translations
        for (key, value) in results {
            let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
            if !trimmed.isEmpty { merged[key] = trimmed }
        }
        translations = merged
        scheduleSave()
    }

    func fail(_ error: Error, attempted: [TranslationJob]) {
        onDevicePending.removeAll()
        isRunningOnDevice = false
        onDeviceDisabled = true
    }

    func runFinished() {
        isRunningOnDevice = false
        if !onDevicePending.isEmpty && !onDeviceDisabled && isAutoTranslateEnabled {
            isRunningOnDevice = true
            runTicket &+= 1
        }
    }

    func clearAll() {
        translations.removeAll()
        attemptedIDs.removeAll()
        queuedIDs.removeAll()
        pending.removeAll()
        onDevicePending.removeAll()
        try? FileManager.default.removeItem(at: storageURL)
        Task { await BuiltInTranslatorService.shared.clearReadmeCache() }
    }

    // MARK: - Persistence

    private func loadFromDisk() {
        guard let data = try? Data(contentsOf: storageURL),
              let decoded = try? JSONDecoder().decode([String: String].self, from: data) else { return }
        translations = decoded
    }

    private func scheduleSave() {
        saveTask?.cancel()
        let snapshot = translations.count > 6_000
            ? Dictionary(uniqueKeysWithValues: translations.prefix(6_000).map { ($0.key, $0.value) })
            : translations
        let url = storageURL
        saveTask = Task.detached(priority: .utility) {
            try? await Task.sleep(nanoseconds: 1_000_000_000)
            guard !Task.isCancelled, let data = try? JSONEncoder().encode(snapshot) else { return }
            try? data.write(to: url, options: .atomic)
        }
    }
}

/// Invisible host that owns the optional iOS 18+ `translationTask` offline fallback session.
struct TranslationHostView: View {
    @ObservedObject var center: TranslationCenter

    var body: some View {
        #if canImport(Translation)
        if #available(iOS 18.0, *) {
            TranslationTaskRunner(center: center)
        } else {
            Color.clear.frame(width: 0, height: 0)
        }
        #else
        Color.clear.frame(width: 0, height: 0)
        #endif
    }
}

#if canImport(Translation)
@available(iOS 18.0, *)
private struct TranslationTaskRunner: View {
    @ObservedObject var center: TranslationCenter
    @State private var configuration: TranslationSession.Configuration?

    var body: some View {
        Color.clear
            .frame(width: 1, height: 1)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
            .translationTask(configuration) { [center] session in
                await Self.drain(session: session, center: center)
            }
            .onChange(of: center.runTicket) { _ in
                if configuration == nil {
                    configuration = TranslationSession.Configuration(
                        source: Locale.Language(identifier: "en"),
                        target: Locale.Language(identifier: "zh-Hans")
                    )
                } else {
                    configuration?.invalidate()
                }
            }
    }

    private static func drain(session: TranslationSession, center: TranslationCenter) async {
        while true {
            let batch = await center.nextBatch()
            if batch.isEmpty {
                await center.runFinished()
                return
            }
            let requests = batch.map { TranslationSession.Request(sourceText: $0.text, clientIdentifier: $0.id) }
            do {
                let responses = try await session.translations(from: requests)
                var results: [String: String] = [:]
                for response in responses {
                    if let identifier = response.clientIdentifier {
                        results[identifier] = response.targetText
                    }
                }
                await center.complete(results, attempted: batch)
            } catch {
                await center.fail(error, attempted: batch)
                return
            }
        }
    }
}
#endif

enum GBSystemTranslation {
    static var isPresentationAvailable: Bool {
        #if canImport(Translation)
        if #available(iOS 17.4, *) {
            return true
        }
        return false
        #else
        return false
        #endif
    }
}

/// Optional system translation overlay (iOS 17.4+).
struct GBTranslatePresentationModifier: ViewModifier {
    @Binding var isPresented: Bool
    let text: String

    func body(content: Content) -> some View {
        #if canImport(Translation)
        if #available(iOS 17.4, *) {
            content.translationPresentation(isPresented: $isPresented, text: text)
        } else {
            content
        }
        #else
        content
        #endif
    }
}

import SwiftUI
import Combine
import CryptoKit
#if canImport(Translation)
import Translation
#endif

// MARK: - Developer Glossary Polish (Fixes Common Machine-Translation Bloopers on GitHub Repos)

enum GBTranslationPolish {
    private static let replacements: [(String, String)] = [
        ("法学硕士", "大语言模型 (LLM)"),
        ("法学博士", "大模型"),
        ("大型语言模型", "大语言模型"),
        ("人工智能代理", "AI 智能体"),
        ("AI 代理", "AI 智能体"),
        ("AI代理", "AI 智能体"),
        ("开源代理", "开源 AI 智能体"),
        ("代理技能", "AI 智能体技能"),
        ("代理工程平台", "AI 智能体工程平台"),
        ("克劳德", "Claude"),
        ("存储库", "仓库"),
        ("拉取请求", "PR"),
        ("星标", "Star"),
        ("命令行界面", "命令行工具 (CLI)"),
        ("终端用户界面", "终端界面 (TUI)")
    ]

    static func polish(_ raw: String) -> String {
        var text = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return text }
        for (wrong, better) in replacements {
            if text.contains(wrong) {
                text = text.replacingOccurrences(of: wrong, with: better)
            }
        }
        return text
    }
}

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
            if cleanCheck.count < 3 || !GBTextHeuristics.isMostlyLatin(cleanCheck) {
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

// MARK: - 4-Provider Circuit-Breaker Cloud Translator (Immune to 429 & Single-Domain Blocking!)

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

    private enum Provider: String, CaseIterable {
        case clients5   // clients5.google.com native multi-q batching (no delimiter!)
        case twOb       // translate.google.com client=tw-ob
        case gtx        // translate.googleapis.com client=gtx
        case myMemory   // api.mymemory.translated.net (non-Google independent domain, parallelized!)
    }

    private let session: URLSession
    private let readmeCacheDir: URL
    private var readmeMemoryCache: [String: String] = [:]
    private var cooldownUntil: [Provider: Date] = [:]
    private static let batchDelimiter = "§0§"

    init() {
        let cfg = URLSessionConfiguration.default
        cfg.timeoutIntervalForRequest = 5
        cfg.timeoutIntervalForResource = 12
        cfg.httpMaximumConnectionsPerHost = 6
        self.session = URLSession(configuration: cfg)

        let base = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSTemporaryDirectory())
        let dir = base.appendingPathComponent("GitBookReadmeTrans_v2", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        self.readmeCacheDir = dir
    }

    private func isAvailable(_ provider: Provider) -> Bool {
        guard let until = cooldownUntil[provider] else { return true }
        return Date() >= until
    }

    private func tripCircuit(_ provider: Provider, seconds: TimeInterval = 180) {
        cooldownUntil[provider] = Date().addingTimeInterval(seconds)
    }

    func resetCircuitBreakers() {
        cooldownUntil.removeAll()
    }

    /// Translates up to 12 texts cleanly with automatic circuit-breaking across 4 independent endpoints.
    func translateBatchToChinese(_ texts: [String]) async -> [String?] {
        guard !texts.isEmpty else { return [] }

        // 1. Primary: Google clients5 native multi-q POST (fast, zero delimiter fragility, resistant to gtx 429)
        if isAvailable(.clients5) {
            if let batch = await translateViaClients5Batch(texts, sourceLang: "auto", targetLang: "zh-CN") {
                return batch.map { $0.map(GBTranslationPolish.polish) }
            }
        }

        // 2. Secondary: translate.google.com client=tw-ob batch POST
        if isAvailable(.twOb) {
            if let batch = await translateViaSingleEndpointBatch(
                host: "translate.google.com",
                client: "tw-ob",
                provider: .twOb,
                texts: texts,
                sourceLang: "auto",
                targetLang: "zh-CN"
            ) {
                return batch.map { $0.map(GBTranslationPolish.polish) }
            }
        }

        // 3. Tertiary: translate.googleapis.com client=gtx batch POST
        if isAvailable(.gtx) {
            if let batch = await translateViaSingleEndpointBatch(
                host: "translate.googleapis.com",
                client: "gtx",
                provider: .gtx,
                texts: texts,
                sourceLang: "auto",
                targetLang: "zh-CN"
            ) {
                return batch.map { $0.map(GBTranslationPolish.polish) }
            }
        }

        // 4. Independent non-Google fallback: MyMemory CONCURRENT TaskGroup (never sequential 90s stall!)
        if isAvailable(.myMemory) {
            let results = await translateViaMyMemoryConcurrent(texts, sourceLang: "en", targetLang: "zh-CN")
            if results.contains(where: { $0 != nil }) {
                return results.map { $0.map(GBTranslationPolish.polish) }
            }
        }

        return Array(repeating: nil, count: texts.count)
    }

    func translateSingle(_ text: String, sourceLang: String = "auto", targetLang: String = "zh-CN") async -> String? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }

        if isAvailable(.clients5),
           let batch = await translateViaClients5Batch([trimmed], sourceLang: sourceLang, targetLang: targetLang),
           let first = batch.first ?? nil, !first.isEmpty {
            return targetLang.hasPrefix("zh") ? GBTranslationPolish.polish(first) : first
        }
        if isAvailable(.twOb),
           let out = await translateViaSingleEndpoint(host: "translate.google.com", client: "tw-ob", provider: .twOb, text: trimmed, sourceLang: sourceLang, targetLang: targetLang) {
            return targetLang.hasPrefix("zh") ? GBTranslationPolish.polish(out) : out
        }
        if isAvailable(.gtx),
           let out = await translateViaSingleEndpoint(host: "translate.googleapis.com", client: "gtx", provider: .gtx, text: trimmed, sourceLang: sourceLang, targetLang: targetLang) {
            return targetLang.hasPrefix("zh") ? GBTranslationPolish.polish(out) : out
        }
        if isAvailable(.myMemory),
           let mm = await translateViaMyMemory(trimmed, sourceLang: sourceLang == "auto" ? "en" : sourceLang, targetLang: targetLang) {
            return targetLang.hasPrefix("zh") ? GBTranslationPolish.polish(mm) : mm
        }
        return nil
    }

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

        var chunks: [[(segIndex: Int, prefix: String, masked: String, spans: [String])]] = []
        var current: [(segIndex: Int, prefix: String, masked: String, spans: [String])] = []
        var currentLen = 0
        for entry in translatableEntries {
            if !current.isEmpty && (current.count >= 12 || currentLen + entry.masked.count > 1_500) {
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

    // MARK: - Provider 1: Google clients5 Native Multi-q POST

    private func formEncode(_ text: String) -> String? {
        var allowed = CharacterSet.urlQueryAllowed
        allowed.remove(charactersIn: "+&=")
        return text.addingPercentEncoding(withAllowedCharacters: allowed)
    }

    private func translateViaClients5Batch(_ texts: [String], sourceLang: String, targetLang: String) async -> [String?]? {
        guard var comps = URLComponents(string: "https://clients5.google.com/translate_a/t") else { return nil }
        comps.queryItems = [
            URLQueryItem(name: "client", value: "dict-chrome-ex"),
            URLQueryItem(name: "sl", value: sourceLang),
            URLQueryItem(name: "tl", value: targetLang)
        ]
        guard let url = comps.url else { return nil }

        let pairs = texts.compactMap { t -> String? in
            guard let enc = formEncode(t) else { return nil }
            return "q=" + enc
        }
        guard pairs.count == texts.count,
              let bodyData = pairs.joined(separator: "&").data(using: .utf8) else { return nil }

        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.timeoutInterval = 5
        req.httpBody = bodyData
        req.setValue("application/x-www-form-urlencoded; charset=utf-8", forHTTPHeaderField: "Content-Type")
        req.setValue("Mozilla/5.0 (iPhone; CPU iPhone OS 18_2 like Mac OS X) AppleWebKit/605.1.15", forHTTPHeaderField: "User-Agent")

        do {
            let (data, resp) = try await session.data(for: req)
            guard let http = resp as? HTTPURLResponse else {
                tripCircuit(.clients5, seconds: 60)
                return nil
            }
            if http.statusCode == 429 || http.statusCode == 403 {
                tripCircuit(.clients5, seconds: 240)
                return nil
            }
            guard (200...299).contains(http.statusCode),
                  let json = try? JSONSerialization.jsonObject(with: data) as? [Any] else {
                tripCircuit(.clients5, seconds: 60)
                return nil
            }
            if texts.count == 1 {
                if let str = json.first as? String, !str.isEmpty {
                    return [str.trimmingCharacters(in: .whitespacesAndNewlines)]
                }
                if let inner = json.first as? [Any], let str = inner.first as? String, !str.isEmpty {
                    return [str.trimmingCharacters(in: .whitespacesAndNewlines)]
                }
                return nil
            }
            guard json.count == texts.count else { return nil }
            var out: [String?] = []
            for item in json {
                if let arr = item as? [Any], let str = arr.first as? String {
                    let trimmed = str.trimmingCharacters(in: .whitespacesAndNewlines)
                    out.append(trimmed.isEmpty ? nil : trimmed)
                } else if let str = item as? String {
                    let trimmed = str.trimmingCharacters(in: .whitespacesAndNewlines)
                    out.append(trimmed.isEmpty ? nil : trimmed)
                } else {
                    out.append(nil)
                }
            }
            return out.contains(where: { $0 != nil }) ? out : nil
        } catch {
            tripCircuit(.clients5, seconds: 90)
            return nil
        }
    }

    // MARK: - Provider 2 & 3: Google tw-ob / gtx Batch POST

    private func translateViaSingleEndpointBatch(
        host: String,
        client: String,
        provider: Provider,
        texts: [String],
        sourceLang: String,
        targetLang: String
    ) async -> [String?]? {
        if texts.count == 1 {
            guard let single = await translateViaSingleEndpoint(host: host, client: client, provider: provider, text: texts[0], sourceLang: sourceLang, targetLang: targetLang) else {
                return nil
            }
            return [single]
        }
        let sanitized = texts.map { $0.replacingOccurrences(of: Self.batchDelimiter, with: " ") }
        let joined = sanitized.joined(separator: "\n\(Self.batchDelimiter)\n")
        guard let raw = await translateViaSingleEndpoint(host: host, client: client, provider: provider, text: joined, sourceLang: sourceLang, targetLang: targetLang) else {
            return nil
        }
        let parts = raw.components(separatedBy: Self.batchDelimiter)
        guard parts.count == texts.count else { return nil }
        return parts.map {
            let trimmed = $0.trimmingCharacters(in: .whitespacesAndNewlines)
            return trimmed.isEmpty ? nil : trimmed
        }
    }

    private func translateViaSingleEndpoint(
        host: String,
        client: String,
        provider: Provider,
        text: String,
        sourceLang: String,
        targetLang: String
    ) async -> String? {
        guard var comps = URLComponents(string: "https://\(host)/translate_a/single") else { return nil }
        comps.queryItems = [
            URLQueryItem(name: "client", value: client),
            URLQueryItem(name: "sl", value: sourceLang),
            URLQueryItem(name: "tl", value: targetLang),
            URLQueryItem(name: "dt", value: "t")
        ]
        guard let url = comps.url,
              let encoded = formEncode(text),
              let bodyData = ("q=" + encoded).data(using: .utf8) else { return nil }

        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.timeoutInterval = 5
        req.httpBody = bodyData
        req.setValue("application/x-www-form-urlencoded; charset=utf-8", forHTTPHeaderField: "Content-Type")
        req.setValue("Mozilla/5.0 (iPhone; CPU iPhone OS 18_2 like Mac OS X) AppleWebKit/605.1.15", forHTTPHeaderField: "User-Agent")

        do {
            let (data, resp) = try await session.data(for: req)
            guard let http = resp as? HTTPURLResponse else {
                tripCircuit(provider, seconds: 60)
                return nil
            }
            if http.statusCode == 429 || http.statusCode == 403 {
                tripCircuit(provider, seconds: 240)
                return nil
            }
            guard (200...299).contains(http.statusCode),
                  let json = try? JSONSerialization.jsonObject(with: data) as? [Any],
                  let sentences = json.first as? [Any] else {
                tripCircuit(provider, seconds: 60)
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
        } catch {
            tripCircuit(provider, seconds: 90)
            return nil
        }
    }

    // MARK: - Provider 4: MyMemory Parallel Free HTTPS Fallback

    private struct MyMemoryResponse: Decodable {
        struct ResponseData: Decodable {
            let translatedText: String?
        }
        let responseData: ResponseData?
    }

    private func translateViaMyMemoryConcurrent(_ texts: [String], sourceLang: String, targetLang: String) async -> [String?] {
        var results = Array<String?>(repeating: nil, count: texts.count)
        await withTaskGroup(of: (Int, String?).self) { group in
            for (idx, text) in texts.enumerated() {
                group.addTask {
                    let translated = await self.translateViaMyMemory(text, sourceLang: sourceLang, targetLang: targetLang)
                    return (idx, translated)
                }
            }
            for await (idx, translated) in group {
                results[idx] = translated
            }
        }
        if !results.contains(where: { $0 != nil }) {
            tripCircuit(.myMemory, seconds: 120)
        }
        return results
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
        req.timeoutInterval = 5
        req.setValue("GitBook-iOS-Discovery/1.3", forHTTPHeaderField: "User-Agent")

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
/// 4-provider circuit-breaker cloud pipeline (clients5 multi-q -> tw-ob -> gtx -> parallel MyMemory)
/// + iOS 18+ Apple on-device offline backup + developer glossary polish + persistent disk cache.
@MainActor
final class TranslationCenter: ObservableObject {
    @Published private(set) var translations: [String: String] = [:]
    @Published var isAutoTranslateEnabled: Bool {
        didSet {
            UserDefaults.standard.set(isAutoTranslateEnabled, forKey: Self.enabledDefaultsKey)
            if isAutoTranslateEnabled {
                statusMessage = nil
                retryCooldownUntil.removeAll()
                Task { await BuiltInTranslatorService.shared.resetCircuitBreakers() }
                scheduleBatchDrain()
            }
        }
    }
    @Published private(set) var runTicket: Int = 0
    @Published private(set) var statusMessage: String?

    let isSupported: Bool = true
    let isOnDeviceFallbackSupported: Bool

    private var pending: [TranslationJob] = []
    private var queuedIDs: Set<String> = []
    private var retryCooldownUntil: [String: Date] = [:]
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
        self.storageURL = base.appendingPathComponent("gitbook_translations_v3.json")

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
        guard text.count >= 4, GBTextHeuristics.isMostlyLatin(text) else { return nil }
        guard let zh = await BuiltInTranslatorService.shared.translateSingle(text), !zh.isEmpty else {
            return nil
        }
        var merged = translations
        merged[key] = zh
        translations = merged
        retryCooldownUntil.removeValue(forKey: key)
        queuedIDs.remove(key)
        scheduleSave()
        return zh
    }

    func translateReadme(repoID: String, markdown: String) async throws -> String {
        try await BuiltInTranslatorService.shared.translateMarkdownDocument(repoID: repoID, markdown: markdown)
    }

    private func enqueue(key: String, text rawText: String) {
        guard isAutoTranslateEnabled else { return }
        guard translations[key] == nil, !queuedIDs.contains(key) else { return }
        if let until = retryCooldownUntil[key], Date() < until { return }
        let text = String(rawText.trimmingCharacters(in: .whitespacesAndNewlines).prefix(550))
        guard text.count >= 4, GBTextHeuristics.isMostlyLatin(text) else { return }
        queuedIDs.insert(key)
        pending.append(TranslationJob(id: key, text: text))
        scheduleBatchDrain()
    }

    private func scheduleBatchDrain() {
        guard isAutoTranslateEnabled, !pending.isEmpty else { return }
        if isDrainingCloud { return }
        debounceTask?.cancel()
        debounceTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 50_000_000)
            guard let self, !Task.isCancelled else { return }
            await self.drainCloudQueue()
        }
    }

    private func drainCloudQueue() async {
        guard !isDrainingCloud else { return }
        isDrainingCloud = true
        defer { isDrainingCloud = false }

        while isAutoTranslateEnabled && !pending.isEmpty {
            let batchCount = min(10, pending.count)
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
                    retryCooldownUntil.removeValue(forKey: job.id)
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
                    let retryAt = Date().addingTimeInterval(15)
                    for job in failedJobs {
                        retryCooldownUntil[job.id] = retryAt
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
        let retryAt = Date().addingTimeInterval(20)
        var merged = translations
        var didUpdate = false
        for job in attempted {
            if let value = results[job.id]?.trimmingCharacters(in: .whitespacesAndNewlines), !value.isEmpty {
                merged[job.id] = GBTranslationPolish.polish(value)
                retryCooldownUntil.removeValue(forKey: job.id)
                didUpdate = true
            } else {
                retryCooldownUntil[job.id] = retryAt
            }
        }
        if didUpdate {
            translations = merged
            scheduleSave()
        }
    }

    func fail(_ error: Error, attempted: [TranslationJob]) {
        let retryAt = Date().addingTimeInterval(20)
        for job in attempted { retryCooldownUntil[job.id] = retryAt }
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
        retryCooldownUntil.removeAll()
        queuedIDs.removeAll()
        pending.removeAll()
        onDevicePending.removeAll()
        try? FileManager.default.removeItem(at: storageURL)
        Task {
            await BuiltInTranslatorService.shared.clearReadmeCache()
            await BuiltInTranslatorService.shared.resetCircuitBreakers()
        }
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

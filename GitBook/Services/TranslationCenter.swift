import SwiftUI
import Combine
#if canImport(Translation)
import Translation
#endif

struct TranslationJob: Sendable, Hashable {
    let id: String
    let text: String
}

/// On-device (Apple Translation framework, iOS 18+) English -> Simplified Chinese for live repo descriptions.
@MainActor
final class TranslationCenter: ObservableObject {
    @Published private(set) var translations: [String: String] = [:]
    @Published var isAutoTranslateEnabled: Bool {
        didSet {
            UserDefaults.standard.set(isAutoTranslateEnabled, forKey: Self.enabledDefaultsKey)
            if isAutoTranslateEnabled {
                sessionDisabled = false
                statusMessage = nil
                kick()
            }
        }
    }
    @Published private(set) var runTicket: Int = 0
    @Published private(set) var statusMessage: String?

    let isSupported: Bool
    private var pending: [TranslationJob] = []
    private var queuedIDs: Set<String> = []
    private var attemptedIDs: Set<String> = []
    private var isRunning = false
    private var sessionDisabled = false
    private var saveTask: Task<Void, Never>?
    private let storageURL: URL
    private static let enabledDefaultsKey = "gb_auto_translate_enabled_v1"

    init() {
        let args = ProcessInfo.processInfo.arguments
        let testing = args.contains("--uitesting-reset") || args.contains("--uitesting")
        var supported = false
        #if canImport(Translation)
        if #available(iOS 18.0, *) {
            supported = true
        }
        #endif
        #if targetEnvironment(simulator)
        supported = false
        #endif
        self.isSupported = supported && !testing
        self.isAutoTranslateEnabled = (UserDefaults.standard.object(forKey: Self.enabledDefaultsKey) as? Bool) ?? true
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        try? FileManager.default.createDirectory(at: base, withIntermediateDirectories: true)
        self.storageURL = base.appendingPathComponent("gitbook_translations_v1.json")
        loadFromDisk()
    }

    // MARK: - Display

    func displayHeadline(for project: RepoProject) -> String {
        if project.hasChineseEditorial { return project.chineseHeadline }
        if isAutoTranslateEnabled, let zh = translations[project.id], !zh.isEmpty { return zh }
        return project.chineseHeadline
    }

    func translatedDescription(for project: RepoProject) -> String? {
        guard !project.hasChineseEditorial, isAutoTranslateEnabled else { return nil }
        return translations[project.id]
    }

    func translation(forKey key: String) -> String? {
        guard isAutoTranslateEnabled else { return nil }
        return translations[key]
    }

    // MARK: - Queue

    func request(_ project: RepoProject) {
        guard !project.hasChineseEditorial else { return }
        let source = project.englishDescription.isEmpty ? project.chineseHeadline : project.englishDescription
        enqueue(key: project.id, text: source)
    }

    func requestText(key: String, text: String) {
        enqueue(key: key, text: text)
    }

    private func enqueue(key: String, text rawText: String) {
        guard isSupported, isAutoTranslateEnabled, !sessionDisabled else { return }
        guard translations[key] == nil, !queuedIDs.contains(key), !attemptedIDs.contains(key) else { return }
        let text = String(rawText.trimmingCharacters(in: .whitespacesAndNewlines).prefix(600))
        guard text.count >= 6, !GBTextHeuristics.containsCJK(text), GBTextHeuristics.isMostlyLatin(text) else { return }
        queuedIDs.insert(key)
        pending.append(TranslationJob(id: key, text: text))
        kick()
    }

    private func kick() {
        guard isSupported, isAutoTranslateEnabled, !sessionDisabled, !isRunning, !pending.isEmpty else { return }
        isRunning = true
        runTicket &+= 1
    }

    func nextBatch(maxCount: Int = 12) -> [TranslationJob] {
        guard !sessionDisabled, isAutoTranslateEnabled else { return [] }
        let batch = Array(pending.prefix(maxCount))
        pending.removeFirst(batch.count)
        return batch
    }

    func complete(_ results: [String: String], attempted: [TranslationJob]) {
        for job in attempted {
            queuedIDs.remove(job.id)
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
        pending.removeAll()
        queuedIDs.removeAll()
        isRunning = false
        sessionDisabled = true
        statusMessage = "系统翻译暂不可用：\(error.localizedDescription)"
    }

    func runFinished() {
        isRunning = false
        if !pending.isEmpty && !sessionDisabled && isAutoTranslateEnabled {
            isRunning = true
            runTicket &+= 1
        }
    }

    func clearAll() {
        translations.removeAll()
        attemptedIDs.removeAll()
        try? FileManager.default.removeItem(at: storageURL)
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
            try? await Task.sleep(nanoseconds: 1_200_000_000)
            guard !Task.isCancelled, let data = try? JSONEncoder().encode(snapshot) else { return }
            try? data.write(to: url, options: .atomic)
        }
    }
}

/// Invisible host that owns the iOS 18 `translationTask` session for the whole app.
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

/// System translation overlay (iOS 17.4+) used for full README translation.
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

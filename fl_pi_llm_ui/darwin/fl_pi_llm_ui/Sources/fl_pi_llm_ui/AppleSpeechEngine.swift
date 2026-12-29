#if os(iOS)
import Flutter
#elseif os(macOS)
import FlutterMacOS
#endif
import AVFoundation
import Foundation

#if compiler(>=6.2) && canImport(Speech)
import Speech
#endif

/// Bridges Apple's iOS 26 / macOS 26 `SpeechAnalyzer` + `SpeechTranscriber` +
/// `SpeechDetector` API to Flutter. On older OSes or older Xcode SDKs,
/// `isAvailable` returns `false` so Dart falls back seamlessly to TinyASR.
final class AppleSpeechBridge: @unchecked Sendable {
    private let sinkBox = SinkBox()

    #if compiler(>=6.2) && canImport(Speech)
    private let _impl: AnyObject?
    #endif

    init() {
        #if compiler(>=6.2) && canImport(Speech)
        if #available(iOS 26.0, macOS 26.0, *) {
            let box = sinkBox
            self._impl = ModernSpeechBridge { payload in
                box.emit(payload)
            }
        } else {
            self._impl = nil
        }
        #endif
    }

    #if compiler(>=6.2) && canImport(Speech)
    @available(iOS 26.0, macOS 26.0, *)
    private var impl: ModernSpeechBridge? {
        _impl as? ModernSpeechBridge
    }
    #endif

    func setEventSink(_ sink: FlutterEventSink?) {
        sinkBox.set(sink)
    }

    func isAvailable(localeId: String, completion: @escaping (Bool) -> Void) {
        #if compiler(>=6.2) && canImport(Speech)
        if #available(iOS 26.0, macOS 26.0, *), let impl {
            Task {
                completion(await impl.isAvailable(localeId: localeId))
            }
            return
        }
        #endif
        completion(false)
    }

    func isInstalled(localeId: String, completion: @escaping (Bool) -> Void) {
        #if compiler(>=6.2) && canImport(Speech)
        if #available(iOS 26.0, macOS 26.0, *), let impl {
            Task {
                completion(await impl.isInstalled(localeId: localeId))
            }
            return
        }
        #endif
        completion(false)
    }

    func installAsset(localeId: String, completion: @escaping (FlutterError?) -> Void) {
        #if compiler(>=6.2) && canImport(Speech)
        if #available(iOS 26.0, macOS 26.0, *), let impl {
            Task {
                do {
                    try await impl.installAsset(localeId: localeId)
                    completion(nil)
                } catch is CancellationError {
                    completion(FlutterError(code: "cancelled", message: "Cancelled", details: nil))
                } catch ModernSpeechError.unsupportedLocale {
                    completion(FlutterError(code: "unsupported_locale", message: "Locale not supported by SpeechAnalyzer", details: nil))
                } catch {
                    completion(FlutterError(code: "install_failed", message: error.localizedDescription, details: nil))
                }
            }
            return
        }
        #endif
        completion(FlutterError(code: "unavailable", message: "SpeechAnalyzer requires iOS 26 / macOS 26", details: nil))
    }

    func cancelInstall() {
        #if compiler(>=6.2) && canImport(Speech)
        if #available(iOS 26.0, macOS 26.0, *), let impl {
            Task {
                await impl.cancelInstall()
            }
        }
        #endif
    }

    func start(sessionId: Int, localeId: String, hotwords: [String], completion: @escaping (FlutterError?) -> Void) {
        #if compiler(>=6.2) && canImport(Speech)
        if #available(iOS 26.0, macOS 26.0, *), let impl {
            Task {
                do {
                    try await impl.start(sessionId: sessionId, localeId: localeId, hotwords: hotwords)
                    completion(nil)
                } catch is CancellationError {
                    completion(FlutterError(code: "cancelled", message: "Cancelled", details: nil))
                } catch ModernSpeechError.permissionDenied {
                    completion(FlutterError(code: "permission_denied", message: "Microphone permission denied", details: nil))
                } catch ModernSpeechError.unsupportedLocale {
                    completion(FlutterError(code: "unsupported_locale", message: "Locale not supported by SpeechAnalyzer", details: nil))
                } catch {
                    completion(FlutterError(code: "start_failed", message: error.localizedDescription, details: nil))
                }
            }
            return
        }
        #endif
        completion(FlutterError(code: "unavailable", message: "SpeechAnalyzer requires iOS 26 / macOS 26", details: nil))
    }

    func finish(sessionId: Int?, completion: @escaping () -> Void) {
        #if compiler(>=6.2) && canImport(Speech)
        if #available(iOS 26.0, macOS 26.0, *), let impl {
            Task {
                await impl.finish(sessionId: sessionId)
                completion()
            }
            return
        }
        #endif
        completion()
    }

    func cancel(sessionId: Int?, completion: @escaping () -> Void) {
        #if compiler(>=6.2) && canImport(Speech)
        if #available(iOS 26.0, macOS 26.0, *), let impl {
            Task {
                await impl.cancel(sessionId: sessionId)
                completion()
            }
            return
        }
        #endif
        completion()
    }

    func unloadIdle(completion: @escaping () -> Void) {
        #if compiler(>=6.2) && canImport(Speech)
        if #available(iOS 26.0, macOS 26.0, *) {
            Task {
                await SpeechModels.endRetention()
                completion()
            }
            return
        }
        #endif
        completion()
    }
}

private final class SinkBox: @unchecked Sendable {
    private let lock = NSLock()
    private var sink: FlutterEventSink?

    func set(_ newSink: FlutterEventSink?) {
        lock.lock()
        sink = newSink
        lock.unlock()
    }

    func emit(_ payload: [String: Any]) {
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            self.lock.lock()
            let current = self.sink
            self.lock.unlock()
            current?(payload)
        }
    }
}

#if compiler(>=6.2) && canImport(Speech)
private enum ModernSpeechError: Error {
    case permissionDenied
    case unsupportedLocale
    case audioFormatUnavailable
}

@available(iOS 26.0, macOS 26.0, *)
private actor ModernSpeechBridge {
    /// Quiet period after SpeechDetector reports silence when text is already finalized.
    private static let autoStopAfterFinalSecs: TimeInterval = 0.8
    /// Quiet period after SpeechDetector reports silence while tail is still volatile
    /// (SpeechTranscriber often keeps the final phrase volatile until finish).
    private static let autoStopAfterVolatileSecs: TimeInterval = 1.1
    /// Fallback when transcript text stops changing even if ambient noise keeps VAD active.
    private static let autoStopTextStallSecs: TimeInterval = 2.2
    /// Initial silence timeout when no text has been recognized yet.
    private static let autoStopInitialSilenceSecs: TimeInterval = 6.0
    /// Hard cap when no text is ever recognized even under constant ambient noise.
    private static let autoStopNoTextMaxSecs: TimeInterval = 12.0
    private static let levelIntervalSecs: TimeInterval = 0.06
    private static let silencePollNanos: UInt64 = 100_000_000

    private static let preferredRegions: [String: String] = [
        "en": "en-US",
        "es": "es-ES",
        "fr": "fr-FR",
        "de": "de-DE",
        "pt": "pt-BR",
        "it": "it-IT",
        "zh-Hans": "zh-CN",
        "zh-Hant": "zh-TW",
        "yue": "zh-HK",
    ]

    private let emit: @Sendable ([String: Any]) -> Void

    private var installProgress: Progress?
    private var installObservation: NSKeyValueObservation?
    private var installCancelled = false

    private var requestGen: UInt64 = 0
    private var runId: UInt64 = 0
    private var activeSessionId: Int?
    private var audioEngine: AVAudioEngine?
    private var configObserver: NSObjectProtocol?
    private var audioSessionActive = false
    private var analyzer: SpeechAnalyzer?
    private var inputContinuation: AsyncStream<AnalyzerInput>.Continuation?
    private var resultsTask: Task<Void, Never>?
    private var detectorTask: Task<Void, Never>?
    private var silenceTask: Task<Void, Never>?
    private var finishing = false

    private var committed = ""
    private var volatileText = ""
    private var lastEmitted = ""
    private var startedAt = Date()
    private var lastTextChangedAt = Date()
    private var lastSpeechEndedAt: Date?
    private var speechActive = false

    init(emit: @escaping @Sendable ([String: Any]) -> Void) {
        self.emit = emit
    }

    private func resolveLocale(_ localeId: String) async -> Locale? {
        guard SpeechTranscriber.isAvailable else { return nil }
        let trimmed = localeId.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        let normalized = trimmed.replacingOccurrences(of: "_", with: "-")

        // If user's current system locale shares the same language (e.g. en-GB),
        // prefer it over an arbitrary alphabetical match (e.g. en-CA).
        if !normalized.contains("-") {
            let current = Locale.current
            if current.language.languageCode?.identifier == normalized,
               let matched = await SpeechTranscriber.supportedLocale(equivalentTo: current) {
                return matched
            }
        }
        if let preferred = Self.preferredRegions[normalized],
           let matched = await SpeechTranscriber.supportedLocale(equivalentTo: Locale(identifier: preferred)) {
            return matched
        }
        if let matched = await SpeechTranscriber.supportedLocale(equivalentTo: Locale(identifier: normalized)) {
            return matched
        }
        return nil
    }

    private func isLocaleInstalled(_ locale: Locale) async -> Bool {
        let target = locale.identifier(.bcp47).lowercased()
        let installed = await SpeechTranscriber.installedLocales
        if installed.contains(where: { $0.identifier(.bcp47).lowercased() == target }) {
            return true
        }
        let transcriber = makeTranscriber(locale: locale)
        return await AssetInventory.status(forModules: [transcriber]) == .installed
    }

    func isAvailable(localeId: String) async -> Bool {
        await resolveLocale(localeId) != nil
    }

    func isInstalled(localeId: String) async -> Bool {
        guard let locale = await resolveLocale(localeId) else { return false }
        return await isLocaleInstalled(locale)
    }

    func installAsset(localeId: String) async throws {
        installCancelled = false
        guard let locale = await resolveLocale(localeId) else {
            throw ModernSpeechError.unsupportedLocale
        }
        if await isLocaleInstalled(locale) {
            try? await reserveLocaleWithEviction(locale)
            return
        }
        let transcriber = makeTranscriber(locale: locale)
        let status = await AssetInventory.status(forModules: [transcriber])
        guard status != .unsupported else {
            throw ModernSpeechError.unsupportedLocale
        }
        if installCancelled {
            throw CancellationError()
        }
        try await reserveLocaleWithEviction(locale)
        if installCancelled {
            throw CancellationError()
        }
        guard let request = try await AssetInventory.assetInstallationRequest(supporting: [transcriber]) else {
            return
        }
        if installCancelled {
            request.progress.cancel()
            throw CancellationError()
        }

        installObservation?.invalidate()
        installObservation = nil
        let progress = request.progress
        installProgress = progress
        let emitFn = emit
        installObservation = progress.observe(\.fractionCompleted, options: [.initial, .new]) { p, _ in
            let fraction = p.totalUnitCount > 0 ? p.fractionCompleted : -1.0
            emitFn(["kind": "installProgress", "fraction": fraction])
        }
        defer {
            installObservation?.invalidate()
            installObservation = nil
            if installProgress === progress {
                installProgress = nil
            }
        }

        do {
            try await request.downloadAndInstall()
        } catch {
            if progress.isCancelled || installCancelled {
                throw CancellationError()
            }
            throw error
        }
        if progress.isCancelled || installCancelled {
            throw CancellationError()
        }
    }

    func cancelInstall() {
        installCancelled = true
        installProgress?.cancel()
    }

    func start(sessionId: Int, localeId: String, hotwords: [String]) async throws {
        // Claim request generation before the first await so any newer start()
        // or cancel() during teardown supersedes this request rather than the
        // older start reclaiming ownership when teardown resumes.
        requestGen &+= 1
        let myGen = requestGen
        await teardown(sendDone: true)
        guard myGen == requestGen else {
            throw CancellationError()
        }
        runId &+= 1
        let startRun = runId
        activeSessionId = sessionId

        func checkActive() throws {
            if startRun != runId || myGen != requestGen {
                throw CancellationError()
            }
        }

        var createdAnalyzer: SpeechAnalyzer?
        do {
            let granted = await requestMicPermission()
            try checkActive()
            guard granted else {
                throw ModernSpeechError.permissionDenied
            }

            guard let locale = await resolveLocale(localeId) else {
                throw ModernSpeechError.unsupportedLocale
            }
            try checkActive()

            let transcriber = makeTranscriber(locale: locale)
            if !(await isLocaleInstalled(locale)) {
                try checkActive()
                try await installAsset(localeId: localeId)
            } else {
                try? await reserveLocaleWithEviction(locale)
            }
            try checkActive()

            let detector = SpeechDetector(
                detectionOptions: .init(sensitivityLevel: .high),
                reportResults: true
            )
            let modules: [any SpeechModule] = [transcriber, detector]

            let newAnalyzer = SpeechAnalyzer(
                modules: modules,
                options: .init(priority: .userInitiated, modelRetention: .lingering)
            )
            createdAnalyzer = newAnalyzer
            if !hotwords.isEmpty {
                let ctx = AnalysisContext()
                ctx.contextualStrings[.general] = hotwords
                try await newAnalyzer.setContext(ctx)
                try checkActive()
            }

            try activateAudioSession()

            let engine = AVAudioEngine()
            let inputNode = engine.inputNode
            let hwFormat = inputNode.outputFormat(forBus: 0)
            guard hwFormat.sampleRate > 0, hwFormat.channelCount > 0 else {
                throw ModernSpeechError.audioFormatUnavailable
            }

            guard let targetFormat = await SpeechAnalyzer.bestAvailableAudioFormat(
                compatibleWith: modules,
                considering: hwFormat
            ) else {
                throw ModernSpeechError.audioFormatUnavailable
            }
            try checkActive()

            guard let converter = AVAudioConverter(from: hwFormat, to: targetFormat) else {
                throw ModernSpeechError.audioFormatUnavailable
            }

            try await newAnalyzer.prepareToAnalyze(in: targetFormat)
            try checkActive()

            let (inputStream, continuation) = AsyncStream<AnalyzerInput>.makeStream()

            let now = Date()
            self.audioEngine = engine
            self.analyzer = newAnalyzer
            self.inputContinuation = continuation
            self.finishing = false
            self.committed = ""
            self.volatileText = ""
            self.lastEmitted = ""
            self.startedAt = now
            self.lastTextChangedAt = now
            self.lastSpeechEndedAt = nil
            self.speechActive = false

            let emitFn = emit
            let levelState = LevelThrottle(interval: Self.levelIntervalSecs)
            let bufferSize: AVAudioFrameCount = 1024

            inputNode.installTap(onBus: 0, bufferSize: bufferSize, format: hwFormat) { buffer, _ in
                if let rms = levelState.sampleIfDue(buffer) {
                    emitFn(["kind": "level", "sessionId": sessionId, "level": Double(rms)])
                }
                if let converted = convertBuffer(buffer, using: converter, to: targetFormat) {
                    continuation.yield(AnalyzerInput(buffer: converted))
                }
            }

            self.configObserver = NotificationCenter.default.addObserver(
                forName: .AVAudioEngineConfigurationChange,
                object: engine,
                queue: nil
            ) { [weak self] _ in
                guard let self else { return }
                Task {
                    await self.finishInternal(expectedRun: startRun)
                }
            }

            engine.prepare()
            try engine.start()
            try await newAnalyzer.start(inputSequence: inputStream)
            try checkActive()

            emit(["kind": "ready", "sessionId": sessionId])

            resultsTask = Task { [weak self] in
                do {
                    for try await result in transcriber.results {
                        guard let self else { break }
                        await self.handleTranscription(run: startRun, result: result)
                    }
                } catch is CancellationError {
                    // Expected on cancel.
                } catch {
                    guard let self else { return }
                    await self.handleStreamError(run: startRun, message: error.localizedDescription)
                }
            }

            detectorTask = Task { [weak self] in
                do {
                    for try await result in detector.results {
                        guard let self else { break }
                        await self.handleSpeechDetection(run: startRun, detected: result.speechDetected)
                    }
                } catch {
                    // Non-fatal: transcription still drives activity timestamps.
                }
            }

            silenceTask = Task { [weak self] in
                while !Task.isCancelled {
                    try? await Task.sleep(nanoseconds: Self.silencePollNanos)
                    guard !Task.isCancelled, let self else { break }
                    if await self.checkAutoStop(run: startRun) {
                        break
                    }
                }
            }
        } catch {
            if startRun == runId {
                if self.analyzer == nil, let createdAnalyzer {
                    await createdAnalyzer.cancelAndFinishNow()
                }
                await teardown(sendDone: false)
            } else if let createdAnalyzer {
                // Another start()/cancel() already tore down this run's audio session;
                // only cancel the local analyzer without touching the newer run's state.
                await createdAnalyzer.cancelAndFinishNow()
            }
            throw error
        }
    }

    func finish(sessionId: Int?) async {
        if let sessionId, activeSessionId != sessionId {
            return
        }
        await finishInternal(expectedRun: runId)
    }

    func cancel(sessionId: Int?) async {
        if let sessionId, activeSessionId != sessionId {
            return
        }
        requestGen &+= 1
        await teardown(sendDone: true)
    }

    private func finishInternal(expectedRun: UInt64) async {
        guard expectedRun == runId, !finishing, let activeAnalyzer = analyzer else { return }
        finishing = true
        silenceTask?.cancel()
        silenceTask = nil
        detectorTask?.cancel()
        detectorTask = nil

        stopAudioEngine()
        inputContinuation?.finish()
        inputContinuation = nil

        var finalizeOk = true
        do {
            try await activeAnalyzer.finalizeAndFinishThroughEndOfInput()
        } catch {
            finalizeOk = false
        }

        if let task = resultsTask {
            if !finalizeOk {
                task.cancel()
            } else {
                // Bound final drain so an unresponsive stream can never hang finish().
                let timeout = Task {
                    try? await Task.sleep(nanoseconds: 1_500_000_000)
                    task.cancel()
                }
                await task.value
                timeout.cancel()
            }
        }

        guard expectedRun == runId else { return }
        emitTranscript(isFinal: true)
        await teardown(sendDone: true)
    }

    private func teardown(sendDone: Bool) async {
        let hadSession = activeSessionId != nil || analyzer != nil || audioEngine != nil
        let endedSessionId = activeSessionId
        runId &+= 1
        activeSessionId = nil
        finishing = false
        silenceTask?.cancel()
        silenceTask = nil
        detectorTask?.cancel()
        detectorTask = nil
        resultsTask?.cancel()
        resultsTask = nil

        stopAudioEngine()
        inputContinuation?.finish()
        inputContinuation = nil

        if let activeAnalyzer = analyzer {
            analyzer = nil
            await activeAnalyzer.cancelAndFinishNow()
        }

        if sendDone, hadSession, let endedSessionId {
            emit(["kind": "done", "sessionId": endedSessionId])
        }
    }

    private func activateAudioSession() throws {
        #if os(iOS)
        let audioSession = AVAudioSession.sharedInstance()
        try audioSession.setCategory(
            .playAndRecord,
            mode: .measurement,
            options: [.duckOthers, .defaultToSpeaker, .allowBluetoothHFP]
        )
        try audioSession.setActive(true, options: .notifyOthersOnDeactivation)
        audioSessionActive = true
        #endif
    }

    private func stopAudioEngine() {
        if let observer = configObserver {
            configObserver = nil
            NotificationCenter.default.removeObserver(observer)
        }
        if let engine = audioEngine {
            audioEngine = nil
            engine.inputNode.removeTap(onBus: 0)
            engine.stop()
        }
        deactivateAudioSessionIfOwned()
    }

    private func deactivateAudioSessionIfOwned() {
        #if os(iOS)
        guard audioSessionActive else { return }
        audioSessionActive = false
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
        #endif
    }

    private func handleTranscription(run: UInt64, result: SpeechTranscriber.Result) {
        guard run == runId else { return }
        let piece = String(result.text.characters)
        let prevFull = joinSegments(committed, volatileText)
        if result.isFinal {
            committed = joinSegments(committed, piece)
            volatileText = ""
        } else {
            volatileText = piece
        }
        let nextFull = joinSegments(committed, volatileText)
        if nextFull != prevFull && !nextFull.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            lastTextChangedAt = Date()
        }
        emitTranscript(isFinal: false)
    }

    private func handleSpeechDetection(run: UInt64, detected: Bool) {
        guard run == runId else { return }
        if detected {
            speechActive = true
            lastSpeechEndedAt = nil
        } else {
            if speechActive || lastSpeechEndedAt == nil {
                lastSpeechEndedAt = Date()
            }
            speechActive = false
        }
    }

    private func handleStreamError(run: UInt64, message: String) async {
        guard run == runId else { return }
        if let sessionId = activeSessionId {
            emit(["kind": "error", "sessionId": sessionId, "error": message])
        }
        await teardown(sendDone: true)
    }

    private func checkAutoStop(run: UInt64) async -> Bool {
        guard run == runId, !finishing, analyzer != nil else { return true }
        let now = Date()
        let hasText = !committed.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            || !volatileText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        let hasVolatile = !volatileText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty

        let shouldStop: Bool
        if !hasText {
            if now.timeIntervalSince(startedAt) >= Self.autoStopNoTextMaxSecs {
                shouldStop = true
            } else if speechActive {
                shouldStop = false
            } else {
                let silentSince = lastSpeechEndedAt ?? startedAt
                shouldStop = now.timeIntervalSince(silentSince) >= Self.autoStopInitialSilenceSecs
            }
        } else {
            let textQuiet = now.timeIntervalSince(lastTextChangedAt)
            if !speechActive {
                let speechQuiet = now.timeIntervalSince(lastSpeechEndedAt ?? lastTextChangedAt)
                if !hasVolatile {
                    shouldStop = speechQuiet >= Self.autoStopAfterFinalSecs
                        && textQuiet >= Self.autoStopAfterFinalSecs
                } else {
                    shouldStop = speechQuiet >= Self.autoStopAfterVolatileSecs
                        && textQuiet >= Self.autoStopAfterVolatileSecs
                }
            } else {
                // Fallback when ambient noise keeps SpeechDetector active even after the user stopped talking.
                shouldStop = textQuiet >= Self.autoStopTextStallSecs
            }
        }
        if shouldStop {
            await finishInternal(expectedRun: run)
            return true
        }
        return false
    }

    private func emitTranscript(isFinal: Bool) {
        guard let sessionId = activeSessionId else { return }
        let full = joinSegments(committed, volatileText)
        if !isFinal && full == lastEmitted {
            return
        }
        lastEmitted = full
        emit([
            "kind": "transcript",
            "sessionId": sessionId,
            "committed": committed,
            "text": full,
            "isFinal": isFinal,
        ])
    }

    private func makeTranscriber(locale: Locale) -> SpeechTranscriber {
        SpeechTranscriber(
            locale: locale,
            transcriptionOptions: [],
            reportingOptions: [.volatileResults, .fastResults],
            attributeOptions: []
        )
    }

    private func reserveLocaleWithEviction(_ locale: Locale) async throws {
        let target = locale.identifier(.bcp47).lowercased()
        let reserved = await AssetInventory.reservedLocales
        if reserved.contains(where: { $0.identifier(.bcp47).lowercased() == target }) {
            return
        }
        if reserved.count >= AssetInventory.maximumReservedLocales, let oldest = reserved.first {
            _ = await AssetInventory.release(reservedLocale: oldest)
        }
        _ = try await AssetInventory.reserve(locale: locale)
    }

    private func requestMicPermission() async -> Bool {
        #if os(iOS)
        switch AVAudioApplication.shared.recordPermission {
        case .granted:
            return true
        case .denied:
            return false
        case .undetermined:
            return await AVAudioApplication.requestRecordPermission()
        @unknown default:
            return false
        }
        #elseif os(macOS)
        switch AVCaptureDevice.authorizationStatus(for: .audio) {
        case .authorized:
            return true
        case .denied, .restricted:
            return false
        case .notDetermined:
            return await AVCaptureDevice.requestAccess(for: .audio)
        @unknown default:
            return false
        }
        #endif
    }
}

private final class LevelThrottle: @unchecked Sendable {
    private let interval: TimeInterval
    private let lock = NSLock()
    private var lastAt = Date.distantPast

    init(interval: TimeInterval) {
        self.interval = interval
    }

    func sampleIfDue(_ buffer: AVAudioPCMBuffer) -> Float? {
        let now = Date()
        lock.lock()
        let due = now.timeIntervalSince(lastAt) >= interval
        if due { lastAt = now }
        lock.unlock()
        guard due else { return nil }
        return computeRms(buffer)
    }
}

private func computeRms(_ buffer: AVAudioPCMBuffer) -> Float {
    let frames = Int(buffer.frameLength)
    guard frames > 0 else { return 0 }
    let stride = buffer.format.isInterleaved ? Int(buffer.format.channelCount) : 1
    var sumSq: Double = 0
    if let data = buffer.floatChannelData?[0] {
        for i in 0..<frames {
            let s = Double(data[i * stride])
            sumSq += s * s
        }
    } else if let data = buffer.int16ChannelData?[0] {
        for i in 0..<frames {
            let s = Double(data[i * stride]) / 32768.0
            sumSq += s * s
        }
    } else {
        return 0
    }
    let rms = Float(sqrt(sumSq / Double(frames)))
    return min(max(rms, 0), 1)
}

private func convertBuffer(
    _ buffer: AVAudioPCMBuffer,
    using converter: AVAudioConverter,
    to format: AVAudioFormat
) -> AVAudioPCMBuffer? {
    if buffer.format == format {
        guard let copy = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: buffer.frameLength) else {
            return nil
        }
        copy.frameLength = buffer.frameLength
        let srcList = UnsafeMutableAudioBufferListPointer(UnsafeMutablePointer(mutating: buffer.audioBufferList))
        let dstList = UnsafeMutableAudioBufferListPointer(copy.mutableAudioBufferList)
        guard srcList.count == dstList.count else { return nil }
        for i in 0..<srcList.count {
            let bytes = min(Int(srcList[i].mDataByteSize), Int(dstList[i].mDataByteSize))
            if bytes > 0, let src = srcList[i].mData, let dst = dstList[i].mData {
                memcpy(dst, src, bytes)
            }
        }
        return copy
    }

    let ratio = format.sampleRate / buffer.format.sampleRate
    let capacity = AVAudioFrameCount(ceil(Double(buffer.frameLength) * ratio)) + 16
    guard let out = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: capacity) else {
        return nil
    }
    var supplied = false
    var error: NSError?
    let status = converter.convert(to: out, error: &error) { _, outStatus in
        if supplied {
            outStatus.pointee = .noDataNow
            return nil
        }
        supplied = true
        outStatus.pointee = .haveData
        return buffer
    }
    guard error == nil, status != .error, out.frameLength > 0 else {
        return nil
    }
    return out
}

private func joinSegments(_ left: String, _ right: String) -> String {
    if left.isEmpty { return right }
    if right.isEmpty { return left }
    guard let last = left.unicodeScalars.last, let first = right.unicodeScalars.first else {
        return left + right
    }
    let ws = CharacterSet.whitespacesAndNewlines
    if ws.contains(last) || ws.contains(first) {
        return left + right
    }
    let isSpacedWord: (UnicodeScalar) -> Bool = { s in
        let v = s.value
        return (v >= 0x30 && v <= 0x39)
            || (v >= 0x41 && v <= 0x5A)
            || (v >= 0x61 && v <= 0x7A)
            || (v >= 0x00C0 && v <= 0x024F)
            || (v >= 0x0370 && v <= 0x058F)
            || (v >= 0x0590 && v <= 0x06FF)
            || (v >= 0x0900 && v <= 0x097F)
    }
    let isWesternClosingPunct: (UnicodeScalar) -> Bool = { s in
        switch s.value {
        case 0x2E, 0x2C, 0x21, 0x3F, 0x3B, 0x3A, 0x29, 0x5D:
            return true
        default:
            return false
        }
    }
    if (isSpacedWord(last) || isWesternClosingPunct(last)) && isSpacedWord(first) {
        return left + " " + right
    }
    return left + right
}
#endif

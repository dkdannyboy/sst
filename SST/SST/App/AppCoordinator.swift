import Foundation
import Observation
import os.log

private let logger = Logger(subsystem: "com.sst.app", category: "AppCoordinator")

// MARK: - App Coordinator

@Observable
@MainActor
final class AppCoordinator {
    let appState: AppState
    let permissionManager: PermissionManager
    let audioRecorder: AudioRecorder
    let hotkeyManager: HotkeyManager
    let outputHandler: any OutputHandler
    let modelManager: ModelManager
    let postProcessor: TextPostProcessor

    private var engine: (any TranscriptionEngine)?
    private var recordingTimer: Timer?
    private var successTimer: Timer?
    private var currentRecordingURL: URL?

    init() {
        self.appState = AppState()
        self.permissionManager = PermissionManager()
        self.audioRecorder = AudioRecorder()
        self.hotkeyManager = HotkeyManager()
        self.outputHandler = ClipboardOutputHandler()
        self.modelManager = ModelManager()
        self.postProcessor = TextPostProcessor()
    }

    // MARK: - Lifecycle

    func setup() async {
        logger.info("[App] setup started")

        // Check accessibility permission (required for global hotkey)
        let accessibilityGranted = permissionManager.ensureAccessibilityPermission()
        if !accessibilityGranted {
            logger.warning("[Permission] accessibility not granted - hotkey will not work until granted")
        }

        // Register global hotkey
        let hotkeyRegistered = hotkeyManager.register { [weak self] in
            Task { @MainActor in
                self?.toggleRecording()
            }
        }

        if !hotkeyRegistered {
            logger.error("[Hotkey] registration failed - menu bar buttons still work")
            appState.hotkeyAvailable = false
        } else {
            appState.hotkeyAvailable = true
        }

        // Load best available model (prefers small > base > tiny)
        if modelManager.loadBestAvailableModel() {
            guard let modelPath = modelManager.currentModelPath else {
                appState.transitionTo(.error(.modelNotFound))
                return
            }

            let whisperEngine = WhisperTranscriptionEngine(modelPath: modelPath.path)
            do {
                try await whisperEngine.warmup()
                engine = whisperEngine
                appState.transitionTo(.ready)
                logger.info("[App] setup complete, whisper engine ready")
            } catch {
                logger.error("[Engine] warmup failed: \(error.localizedDescription)")
                // Fall back to mock engine
                engine = MockTranscriptionEngine()
                try? await engine?.warmup()
                appState.transitionTo(.ready)
                logger.warning("[App] fell back to mock engine due to model load failure")
            }
        } else {
            logger.warning("[Model] no model found, using mock engine. Download a model for real transcription.")
            engine = MockTranscriptionEngine()
            try? await engine?.warmup()
            appState.transitionTo(.ready)
            appState.modelMissing = true
        }
    }

    func teardown() async {
        logger.info("[App] teardown started")
        hotkeyManager.unregister()
        stopRecordingTimer()
        successTimer?.invalidate()
        successTimer = nil

        if case .recording = appState.phase {
            _ = audioRecorder.stopRecording()
        }

        await engine?.teardown()
        logger.info("[App] teardown complete")
    }

    // MARK: - Main Flow

    func toggleRecording() {
        let currentPhase = appState.phase
        logger.info("[FSM] toggleRecording called in phase: \(currentPhase.displayName)")

        switch currentPhase {
        case .idle, .ready, .success:
            startRecordingFlow()
        case .recording:
            stopRecordingFlow()
        case .transcribing:
            logger.info("[FSM] toggle ignored: currently transcribing")
        case .error:
            logger.info("[FSM] retrying from error state")
            startRecordingFlow()
        }
    }

    // MARK: - Manual Error Recovery

    func dismissError() {
        if case .error = appState.phase {
            appState.transitionTo(.ready)
            logger.info("[FSM] error dismissed manually → ready")
        }
    }

    // MARK: - Model Download

    func downloadAndLoadModel() {
        Task {
            logger.info("[Model] starting model download...")
            appState.transitionTo(.transcribing)

            do {
                let modelURL = try await modelManager.downloadModel()
                let whisperEngine = WhisperTranscriptionEngine(modelPath: modelURL.path)
                try await whisperEngine.warmup()

                await engine?.teardown()
                engine = whisperEngine
                appState.modelMissing = false
                appState.transitionTo(.ready)
                logger.info("[App] whisper engine loaded after download")
            } catch {
                logger.error("[Model] download/load failed: \(error.localizedDescription)")
                appState.transitionTo(.error(.modelDownloadFailed(reason: error.localizedDescription)))
            }
        }
    }

    // MARK: - Recording Flow

    private func startRecordingFlow() {
        Task {
            // Check permissions first
            if !permissionManager.allPermissionsGranted {
                let granted = await permissionManager.requestAllPermissions()
                if !granted {
                    appState.transitionTo(.error(.microphonePermissionDenied))
                    logger.error("[Permission] microphone denied, cannot record")
                    return
                }
            }

            // Guard against double-start
            if case .recording = appState.phase {
                logger.warning("[Audio] already recording, ignoring start")
                return
            }

            // Start recording
            do {
                let fileURL = try audioRecorder.startRecording()
                currentRecordingURL = fileURL
                appState.reset()
                appState.transitionTo(.recording)
                startRecordingTimer()
                logger.info("[Audio] recording started → \(fileURL.lastPathComponent)")
            } catch {
                logger.error("[Audio] recording failed to start: \(error.localizedDescription)")
                if let appError = error as? AppError {
                    appState.transitionTo(.error(appError))
                } else {
                    appState.transitionTo(.error(.recordingFailed(underlying: error.localizedDescription)))
                }
            }
        }
    }

    private func stopRecordingFlow() {
        stopRecordingTimer()

        guard let recordingInfo = audioRecorder.stopRecording() else {
            logger.info("[Audio] recording too short (< 0.3s), discarded → ready")
            appState.transitionTo(.ready)
            return
        }

        logger.info("[Audio] recording stopped: \(String(format: "%.1f", recordingInfo.duration))s, file: \(recordingInfo.fileURL.lastPathComponent)")
        appState.transitionTo(.transcribing)
        logger.info("[FSM] recording → transcribing")

        Task {
            do {
                guard let engine = self.engine else {
                    appState.transitionTo(.error(.engineNotReady))
                    return
                }
                let result = try await engine.transcribe(
                    audioFileURL: recordingInfo.fileURL,
                    language: appState.selectedLanguage
                )

                // 후처리 적용
                let processed = postProcessor.process(result.rawText)
                let deliverText = processed.normalizedText.isEmpty ? processed.rawText : processed.normalizedText
                logger.info("[Result] rawText='\(processed.rawText.prefix(80))', normalizedText='\(processed.normalizedText.prefix(80))', deliverText='\(deliverText.prefix(80))'")

                guard !deliverText.isEmpty else {
                    logger.warning("[Result] empty transcription result, skipping clipboard")
                    appState.transitionTo(.ready)
                    return
                }

                appState.lastRawResult = processed.rawText
                appState.lastResult = deliverText
                logger.info("[Engine] transcription complete (\(result.latencyMs)ms): \(deliverText.prefix(50))...")
                if !processed.appliedRules.isEmpty {
                    logger.info("[PostProcess] raw=\(processed.rawText.count)chars → normalized=\(deliverText.count)chars")
                }

                // 클립보드 전달
                let outputResult = await outputHandler.deliver(text: deliverText)
                if outputResult.success {
                    logger.info("[Output] clipboard write succeeded (\(deliverText.count) chars)")
                } else {
                    logger.warning("[Output] delivery failed: \(outputResult.failureReason?.localizedDescription ?? "unknown")")
                }

                // 성공 상태 → 2초 후 ready 복귀
                appState.transitionTo(.success)
                logger.info("[FSM] transcribing → success")
                scheduleSuccessToReady()

                // 임시 파일 정리
                try? FileManager.default.removeItem(at: recordingInfo.fileURL)
            } catch {
                logger.error("[Engine] transcription failed: \(error.localizedDescription)")
                if let appError = error as? AppError {
                    appState.transitionTo(.error(appError))
                } else {
                    appState.transitionTo(.error(.transcriptionFailed(underlying: error.localizedDescription)))
                }
            }
        }
    }

    // MARK: - Recording Timer

    private func startRecordingTimer() {
        appState.recordingDuration = 0
        recordingTimer = Timer.scheduledTimer(withTimeInterval: 0.1, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self = self else { return }
                self.appState.recordingDuration += 0.1
            }
        }
    }

    private func stopRecordingTimer() {
        recordingTimer?.invalidate()
        recordingTimer = nil
    }

    // MARK: - Success → Ready 자동 복귀

    private func scheduleSuccessToReady() {
        successTimer?.invalidate()
        successTimer = Timer.scheduledTimer(withTimeInterval: 2.0, repeats: false) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self = self else { return }
                // 성공 상태에서만 복귀 (에러/녹음 등 다른 상태로 전이된 경우 무시)
                if case .success = self.appState.phase {
                    self.appState.transitionTo(.ready)
                    logger.info("[FSM] success → ready (auto)")
                }
            }
        }
    }
}

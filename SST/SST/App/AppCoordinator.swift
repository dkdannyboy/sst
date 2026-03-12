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

    private let engine: any TranscriptionEngine
    private var recordingTimer: Timer?
    private var currentRecordingURL: URL?

    init() {
        self.appState = AppState()
        self.permissionManager = PermissionManager()
        self.audioRecorder = AudioRecorder()
        self.hotkeyManager = HotkeyManager()
        self.outputHandler = ClipboardOutputHandler()
        self.engine = MockTranscriptionEngine()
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

        // Warm up the engine
        do {
            try await engine.warmup()
            appState.transitionTo(.ready)
            logger.info("[App] setup complete, engine ready")
        } catch {
            logger.error("[Engine] warmup failed: \(error.localizedDescription)")
            appState.transitionTo(.error(.engineNotReady))
        }
    }

    func teardown() async {
        logger.info("[App] teardown started")
        hotkeyManager.unregister()
        stopRecordingTimer()

        if case .recording = appState.phase {
            _ = audioRecorder.stopRecording()
        }

        await engine.teardown()
        logger.info("[App] teardown complete")
    }

    // MARK: - Main Flow

    func toggleRecording() {
        let currentPhase = appState.phase
        logger.info("[FSM] toggleRecording called in phase: \(currentPhase.displayName)")

        switch currentPhase {
        case .idle, .ready:
            startRecordingFlow()
        case .recording:
            stopRecordingFlow()
        case .processing:
            logger.info("[FSM] toggle ignored: currently processing")
        case .error:
            // Clear error and retry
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
        appState.transitionTo(.processing)

        Task {
            do {
                let result = try await engine.transcribe(
                    audioFileURL: recordingInfo.fileURL,
                    language: appState.selectedLanguage
                )

                appState.lastResult = result.text
                logger.info("[Engine] transcription complete (\(result.latencyMs)ms): \(result.text.prefix(50))...")

                // Deliver to output handler
                let outputResult = await outputHandler.deliver(text: result.text)
                if outputResult.success {
                    logger.info("[Output] clipboard write succeeded (\(result.text.count) chars)")
                } else {
                    logger.warning("[Output] delivery failed: \(outputResult.failureReason?.localizedDescription ?? "unknown")")
                }

                appState.transitionTo(.ready)
                logger.info("[FSM] processing → ready")

                // Clean up temp file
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
}

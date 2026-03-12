import AppKit
import Foundation
import Observation
import SwiftUI

// MARK: - Status View Model

@Observable
@MainActor
final class StatusViewModel {
    private let coordinator: AppCoordinator

    init(coordinator: AppCoordinator) {
        self.coordinator = coordinator
    }

    // MARK: - 상태

    var phase: AppPhase {
        coordinator.appState.phase
    }

    var statusText: String {
        phase.displayName
    }

    var statusColor: Color {
        switch phase {
        case .idle: return .gray
        case .ready: return .green
        case .recording: return .red
        case .transcribing: return .yellow
        case .success: return .green
        case .error: return .orange
        }
    }

    var isRecording: Bool {
        if case .recording = phase { return true }
        return false
    }

    var isTranscribing: Bool {
        if case .transcribing = phase { return true }
        return false
    }

    var isSuccess: Bool {
        if case .success = phase { return true }
        return false
    }

    var recordingDuration: TimeInterval {
        coordinator.appState.recordingDuration
    }

    var formattedDuration: String {
        let seconds = Int(recordingDuration) % 60
        let minutes = Int(recordingDuration) / 60
        return String(format: "%d:%02d", minutes, seconds)
    }

    var lastResult: String? {
        coordinator.appState.lastResult
    }

    var truncatedResult: String? {
        guard let result = lastResult, !result.isEmpty else { return nil }
        if result.count > 100 {
            return String(result.prefix(100)) + "..."
        }
        return result
    }

    var errorMessage: String? {
        if case .error(let error) = phase {
            return error.localizedDescription
        }
        return nil
    }

    var selectedLanguage: SupportedLanguage {
        coordinator.appState.selectedLanguage
    }

    var audioLevel: Float {
        coordinator.audioRecorder.currentLevel()
    }

    var hotkeyAvailable: Bool {
        coordinator.appState.hotkeyAvailable
    }

    var modelMissing: Bool {
        coordinator.appState.modelMissing
    }

    // MARK: - 모델 정보

    var currentModelName: String? {
        coordinator.modelManager.activeModelSpec?.displayName
    }

    var currentModelPath: String? {
        coordinator.modelManager.currentModelPath?.path
    }

    // MARK: - 액션

    func toggleRecording() {
        coordinator.toggleRecording()
    }

    func dismissError() {
        coordinator.dismissError()
    }

    func openSystemPreferences() {
        coordinator.permissionManager.openSystemPreferences()
    }

    func toggleLanguage() {
        switch coordinator.appState.selectedLanguage {
        case .korean:
            coordinator.appState.selectedLanguage = .english
        case .english:
            coordinator.appState.selectedLanguage = .korean
        }
    }

    func copyLastResult() {
        guard let result = lastResult else { return }
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setString(result, forType: .string)
    }

    func downloadModel() {
        coordinator.downloadAndLoadModel()
    }

    func selectModelFile() {
        let panel = NSOpenPanel()
        panel.title = "Whisper 모델 파일 선택"
        panel.allowedContentTypes = [.data]
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false

        if panel.runModal() == .OK, let url = panel.url {
            let success = coordinator.modelManager.setManualModelPath(url)
            if success {
                // 엔진 재로드는 앱 재시작 필요 (안전을 위해)
                coordinator.appState.modelMissing = false
            }
        }
    }

    func quitApp() {
        Task {
            await coordinator.teardown()
            NSApplication.shared.terminate(nil)
        }
    }
}

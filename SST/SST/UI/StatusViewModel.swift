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

    // MARK: - Computed Properties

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
        case .processing: return .yellow
        case .error: return .orange
        }
    }

    var isRecording: Bool {
        if case .recording = phase { return true }
        return false
    }

    var isProcessing: Bool {
        if case .processing = phase { return true }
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
        guard let result = lastResult else { return nil }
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

    var languageToggleText: String {
        switch selectedLanguage {
        case .korean: return "English"
        case .english: return "한국어"
        }
    }

    var audioLevel: Float {
        coordinator.audioRecorder.currentLevel()
    }

    var hotkeyAvailable: Bool {
        coordinator.appState.hotkeyAvailable
    }

    // MARK: - Actions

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

    func quitApp() {
        Task {
            await coordinator.teardown()
            NSApplication.shared.terminate(nil)
        }
    }
}

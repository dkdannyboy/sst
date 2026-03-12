import Foundation
import Observation

// MARK: - App Phase

enum AppPhase: Sendable, Equatable {
    case idle
    case ready
    case recording
    case processing
    case error(AppError)

    var displayName: String {
        switch self {
        case .idle: return "대기 중"
        case .ready: return "준비됨"
        case .recording: return "녹음 중..."
        case .processing: return "처리 중..."
        case .error: return "오류"
        }
    }

    static func == (lhs: AppPhase, rhs: AppPhase) -> Bool {
        switch (lhs, rhs) {
        case (.idle, .idle),
             (.ready, .ready),
             (.recording, .recording),
             (.processing, .processing):
            return true
        case (.error, .error):
            return true
        default:
            return false
        }
    }
}

// MARK: - App State

@Observable
@MainActor
final class AppState {
    var phase: AppPhase = .idle
    var lastResult: String?
    var lastError: AppError?
    var recordingDuration: TimeInterval = 0
    var selectedLanguage: SupportedLanguage = .korean
    var outputMode: OutputMode = .copyOnly
    var hotkeyAvailable: Bool = false

    func transitionTo(_ newPhase: AppPhase) {
        phase = newPhase
        if case .error(let error) = newPhase {
            lastError = error
        }
    }

    func reset() {
        recordingDuration = 0
    }
}

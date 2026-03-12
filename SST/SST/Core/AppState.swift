import Foundation
import Observation

// MARK: - App Phase

enum AppPhase: Sendable, Equatable {
    case idle
    case ready
    case recording
    case transcribing
    case success
    case error(AppError)

    var displayName: String {
        switch self {
        case .idle: return "대기 중"
        case .ready: return "준비됨"
        case .recording: return "녹음 중"
        case .transcribing: return "전사 중..."
        case .success: return "클립보드에 복사됨"
        case .error: return "오류"
        }
    }

    static func == (lhs: AppPhase, rhs: AppPhase) -> Bool {
        switch (lhs, rhs) {
        case (.idle, .idle),
             (.ready, .ready),
             (.recording, .recording),
             (.transcribing, .transcribing),
             (.success, .success):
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
    var lastRawResult: String?
    var lastError: AppError?
    var recordingDuration: TimeInterval = 0
    var selectedLanguage: SupportedLanguage = .korean
    var outputMode: OutputMode = .copyOnly
    var hotkeyAvailable: Bool = false
    var modelMissing: Bool = false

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

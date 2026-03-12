import Foundation

// MARK: - App Error

enum AppError: LocalizedError, Sendable {
    case microphonePermissionDenied
    case recordingFailed(underlying: String)
    case audioFileCreationFailed
    case transcriptionFailed(underlying: String)
    case clipboardWriteFailed
    case engineNotReady
    case invalidStateTransition(from: String, to: String)
    case modelNotFound
    case modelLoadFailed(reason: String)
    case modelDownloadFailed(reason: String)

    var errorDescription: String? {
        switch self {
        case .microphonePermissionDenied:
            return "마이크 접근 권한이 거부되었습니다. 시스템 환경설정에서 마이크 권한을 허용해주세요."
        case .recordingFailed(let underlying):
            return "녹음에 실패했습니다: \(underlying)"
        case .audioFileCreationFailed:
            return "오디오 파일 생성에 실패했습니다."
        case .transcriptionFailed(let underlying):
            return "전사에 실패했습니다: \(underlying)"
        case .clipboardWriteFailed:
            return "클립보드에 복사하지 못했습니다."
        case .engineNotReady:
            return "전사 엔진이 아직 준비되지 않았습니다."
        case .invalidStateTransition(let from, let to):
            return "잘못된 상태 전환입니다: \(from) → \(to)"
        case .modelNotFound:
            return "STT 모델을 찾을 수 없습니다. 모델을 다운로드하거나 경로를 지정해주세요."
        case .modelLoadFailed(let reason):
            return "모델 로드에 실패했습니다: \(reason)"
        case .modelDownloadFailed(let reason):
            return "모델 다운로드에 실패했습니다: \(reason)"
        }
    }
}

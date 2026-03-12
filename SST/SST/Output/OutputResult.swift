import Foundation

// MARK: - Output Result

struct OutputResult: Sendable {
    let success: Bool
    let handlerID: String
    let failureReason: OutputFailureReason?
    let fallbackAvailable: Bool

    init(
        success: Bool,
        handlerID: String,
        failureReason: OutputFailureReason? = nil,
        fallbackAvailable: Bool = false
    ) {
        self.success = success
        self.handlerID = handlerID
        self.failureReason = failureReason
        self.fallbackAvailable = fallbackAvailable
    }
}

// MARK: - Output Failure Reason

enum OutputFailureReason: LocalizedError, Sendable {
    case permissionDenied
    case clipboardLocked
    case timeout
    case unknown(String)

    var errorDescription: String? {
        switch self {
        case .permissionDenied:
            return "출력 권한이 거부되었습니다."
        case .clipboardLocked:
            return "클립보드가 잠겨 있습니다."
        case .timeout:
            return "출력 시간이 초과되었습니다."
        case .unknown(let message):
            return "알 수 없는 오류: \(message)"
        }
    }
}

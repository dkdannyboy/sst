import Foundation

// MARK: - Supported Language

enum SupportedLanguage: String, CaseIterable, Codable, Sendable {
    case korean = "ko-KR"
    case english = "en-US"

    var displayName: String {
        switch self {
        case .korean: return "한국어"
        case .english: return "English"
        }
    }

    var shortCode: String {
        switch self {
        case .korean: return "ko"
        case .english: return "en"
        }
    }
}

// MARK: - Output Mode

enum OutputMode: String, CaseIterable, Codable, Sendable {
    case copyOnly
    case autoPaste
    case simulatedTyping

    var displayName: String {
        switch self {
        case .copyOnly: return "복사만"
        case .autoPaste: return "자동 붙여넣기"
        case .simulatedTyping: return "타이핑 시뮬레이션"
        }
    }

    var requiresAccessibility: Bool {
        switch self {
        case .copyOnly: return false
        case .autoPaste: return true
        case .simulatedTyping: return true
        }
    }
}

// MARK: - Recording Info

struct RecordingInfo: Sendable {
    let fileURL: URL
    let startTime: Date
    let endTime: Date

    var duration: TimeInterval {
        endTime.timeIntervalSince(startTime)
    }
}

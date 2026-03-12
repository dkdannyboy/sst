import Foundation

// MARK: - Transcription Engine Protocol

protocol TranscriptionEngine: AnyObject, Sendable {
    var engineID: String { get }
    var displayName: String { get }
    var supportedLanguages: [SupportedLanguage] { get }
    var supportsOffline: Bool { get }
    var supportsStreaming: Bool { get }
    var maxRecommendedDuration: TimeInterval { get }

    func warmup() async throws
    func transcribe(audioFileURL: URL, language: SupportedLanguage) async throws -> TranscriptionResult
    func cancelCurrentTask()
    func teardown() async
}

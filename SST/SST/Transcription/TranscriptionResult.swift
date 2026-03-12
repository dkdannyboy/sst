import Foundation

// MARK: - Transcription Result

struct TranscriptionResult: Sendable {
    let text: String
    let languageDetected: SupportedLanguage?
    let latencyMs: Int
    let confidence: Float
    let isPartial: Bool
    let engineID: String
    let timestamp: Date

    init(
        text: String,
        languageDetected: SupportedLanguage? = nil,
        latencyMs: Int,
        confidence: Float,
        isPartial: Bool = false,
        engineID: String,
        timestamp: Date = Date()
    ) {
        self.text = text
        self.languageDetected = languageDetected
        self.latencyMs = latencyMs
        self.confidence = confidence
        self.isPartial = isPartial
        self.engineID = engineID
        self.timestamp = timestamp
    }
}

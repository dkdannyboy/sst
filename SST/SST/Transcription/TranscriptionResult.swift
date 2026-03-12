import Foundation

// MARK: - Transcription Result

struct TranscriptionResult: Sendable {
    let rawText: String
    let normalizedText: String
    let appliedRules: [NormalizationRule]
    let languageDetected: SupportedLanguage?
    let latencyMs: Int
    let confidence: Float
    let isPartial: Bool
    let engineID: String
    let timestamp: Date

    /// 사용자에게 전달할 텍스트 (normalizedText 우선)
    var text: String {
        normalizedText.isEmpty ? rawText : normalizedText
    }

    init(
        rawText: String,
        normalizedText: String = "",
        appliedRules: [NormalizationRule] = [],
        languageDetected: SupportedLanguage? = nil,
        latencyMs: Int,
        confidence: Float,
        isPartial: Bool = false,
        engineID: String,
        timestamp: Date = Date()
    ) {
        self.rawText = rawText
        self.normalizedText = normalizedText
        self.appliedRules = appliedRules
        self.languageDetected = languageDetected
        self.latencyMs = latencyMs
        self.confidence = confidence
        self.isPartial = isPartial
        self.engineID = engineID
        self.timestamp = timestamp
    }
}

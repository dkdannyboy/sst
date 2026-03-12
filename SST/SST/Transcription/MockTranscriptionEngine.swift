@preconcurrency import AVFoundation
import Foundation
import os.log

private let logger = Logger(subsystem: "com.sst.app", category: "MockTranscriptionEngine")

// MARK: - Mock Transcription Engine

final class MockTranscriptionEngine: TranscriptionEngine, @unchecked Sendable {
    let engineID: String = "mock"
    let displayName: String = "Mock Engine (테스트)"
    let supportedLanguages: [SupportedLanguage] = [.korean, .english]
    let supportsOffline: Bool = true
    let supportsStreaming: Bool = false
    let maxRecommendedDuration: TimeInterval = 300.0

    private var isCancelled: Bool = false
    private var isWarmedUp: Bool = false

    func warmup() async throws {
        logger.info("Mock engine warming up...")
        try await Task.sleep(for: .milliseconds(200))
        isWarmedUp = true
        logger.info("Mock engine ready")
    }

    func transcribe(audioFileURL: URL, language: SupportedLanguage) async throws -> TranscriptionResult {
        isCancelled = false

        // Calculate duration from file if possible
        let duration = audioDuration(for: audioFileURL)
        let durationText = String(format: "%.1f", duration)

        logger.info("Mock transcribing: \(audioFileURL.lastPathComponent), language: \(language.rawValue)")

        // Simulate processing delay
        try await Task.sleep(for: .milliseconds(500))

        guard !isCancelled else {
            throw AppError.transcriptionFailed(underlying: "Cancelled")
        }

        let text: String
        switch language {
        case .korean:
            text = "테스트 전사 결과입니다. (녹음 길이: \(durationText)초)"
        case .english:
            text = "This is a test transcription result. (Duration: \(durationText)s)"
        }

        return TranscriptionResult(
            rawText: text,
            languageDetected: language,
            latencyMs: 500,
            confidence: 1.0,
            isPartial: false,
            engineID: engineID
        )
    }

    func cancelCurrentTask() {
        isCancelled = true
        logger.info("Mock engine task cancelled")
    }

    func teardown() async {
        isWarmedUp = false
        logger.info("Mock engine torn down")
    }

    // MARK: - Helpers

    private func audioDuration(for url: URL) -> TimeInterval {
        do {
            let audioFile = try AVAudioFile(forReading: url)
            let frames = audioFile.length
            let sampleRate = audioFile.processingFormat.sampleRate
            guard sampleRate > 0 else { return 0.0 }
            let duration = Double(frames) / sampleRate
            logger.info("[Mock] audio file: \(frames) frames, \(sampleRate)Hz → \(String(format: "%.1f", duration))s")
            return duration
        } catch {
            logger.error("[Mock] failed to read audio file: \(error.localizedDescription)")
            return 0.0
        }
    }
}

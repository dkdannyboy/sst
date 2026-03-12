@preconcurrency import AVFoundation
import Foundation
import os.log
import whisper

private let logger = Logger(subsystem: "com.sst.app", category: "WhisperEngine")

// MARK: - Whisper Transcription Engine

final class WhisperTranscriptionEngine: TranscriptionEngine, @unchecked Sendable {
    let engineID: String = "whisper"
    let displayName: String = "Whisper (whisper.cpp)"
    let supportedLanguages: [SupportedLanguage] = [.korean, .english]
    let supportsOffline: Bool = true
    let supportsStreaming: Bool = false
    let maxRecommendedDuration: TimeInterval = 300.0

    private var context: OpaquePointer?
    private var isCancelled: Bool = false
    private let modelPath: String

    init(modelPath: String) {
        self.modelPath = modelPath
    }

    // MARK: - Lifecycle

    func warmup() async throws {
        let startTime = CFAbsoluteTimeGetCurrent()
        logger.info("[Engine] loading model: \(self.modelPath)")

        let cparams = whisper_context_default_params()
        let ctx = whisper_init_from_file_with_params(modelPath, cparams)

        guard let ctx = ctx else {
            logger.error("[Engine] failed to load model from: \(self.modelPath)")
            throw AppError.modelLoadFailed(reason: "whisper_init_from_file_with_params returned nil")
        }

        self.context = ctx

        let elapsed = (CFAbsoluteTimeGetCurrent() - startTime) * 1000
        logger.info("[Engine] model loaded in \(Int(elapsed))ms")
    }

    func teardown() async {
        if let ctx = context {
            whisper_free(ctx)
            context = nil
            logger.info("[Engine] context freed")
        }
    }

    // MARK: - Transcription

    func transcribe(audioFileURL: URL, language: SupportedLanguage) async throws -> TranscriptionResult {
        guard let ctx = context else {
            throw AppError.engineNotReady
        }

        isCancelled = false
        let startTime = CFAbsoluteTimeGetCurrent()

        // Read audio samples from WAV file
        let samples = try readAudioSamples(from: audioFileURL)
        let audioLengthSec = Double(samples.count) / 16000.0

        logger.info("[Engine] transcribing \(audioFileURL.lastPathComponent): \(String(format: "%.1f", audioLengthSec))s, \(samples.count) samples, language: \(language.shortCode)")

        guard !isCancelled else {
            throw AppError.transcriptionFailed(underlying: "Cancelled")
        }

        // Configure whisper parameters
        var params = whisper_full_default_params(WHISPER_SAMPLING_GREEDY)
        // Metal handles GPU compute; limit CPU threads to avoid overload
        params.n_threads = Int32(min(4, max(ProcessInfo.processInfo.activeProcessorCount / 2, 1)))
        params.no_timestamps = true
        params.single_segment = false
        params.print_special = false
        params.print_progress = false
        params.print_realtime = false
        params.print_timestamps = false

        // Set language
        let langCode = language.shortCode
        logger.info("[Engine] language setting: \(langCode)")

        let langResult = langCode.withCString { cStr in
            params.language = cStr
            return samples.withUnsafeBufferPointer { samplesPtr -> Int32 in
                return whisper_full(ctx, params, samplesPtr.baseAddress, Int32(samples.count))
            }
        }

        guard langResult == 0 else {
            logger.error("[Engine] whisper_full failed with code: \(langResult)")
            throw AppError.transcriptionFailed(underlying: "whisper_full returned \(langResult)")
        }

        guard !isCancelled else {
            throw AppError.transcriptionFailed(underlying: "Cancelled")
        }

        // Collect results
        let nSegments = whisper_full_n_segments(ctx)
        var fullText = ""

        for i in 0..<nSegments {
            if let segmentText = whisper_full_get_segment_text(ctx, i) {
                fullText += String(cString: segmentText)
            }
        }

        // Trim whitespace
        fullText = fullText.trimmingCharacters(in: .whitespacesAndNewlines)

        let elapsed = (CFAbsoluteTimeGetCurrent() - startTime) * 1000

        logger.info("[Engine] transcription complete: \(Int(elapsed))ms, \(nSegments) segments, \(fullText.count) chars")
        logger.info("[Engine] result: \(fullText.prefix(100))")
        logger.info("[Engine] performance: audio=\(String(format: "%.1f", audioLengthSec))s, latency=\(Int(elapsed))ms, ratio=\(String(format: "%.2f", elapsed / 1000.0 / audioLengthSec))x")

        return TranscriptionResult(
            rawText: fullText,
            languageDetected: language,
            latencyMs: Int(elapsed),
            confidence: 1.0,
            isPartial: false,
            engineID: engineID
        )
    }

    func cancelCurrentTask() {
        isCancelled = true
        logger.info("[Engine] cancellation requested")
    }

    // MARK: - Audio Reading

    private func readAudioSamples(from url: URL) throws -> [Float] {
        let audioFile = try AVAudioFile(forReading: url)
        let format = audioFile.processingFormat
        let frameCount = AVAudioFrameCount(audioFile.length)

        logger.info("[Engine] reading audio: \(frameCount) frames, \(format.sampleRate)Hz, \(format.channelCount)ch")

        guard let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frameCount) else {
            throw AppError.transcriptionFailed(underlying: "Failed to create audio buffer")
        }

        try audioFile.read(into: buffer)

        // If already 16kHz mono Float32, use directly
        if format.sampleRate == 16000.0 && format.channelCount == 1 {
            guard let channelData = buffer.floatChannelData?[0] else {
                throw AppError.transcriptionFailed(underlying: "No float channel data")
            }
            return Array(UnsafeBufferPointer(start: channelData, count: Int(buffer.frameLength)))
        }

        // Otherwise, convert to 16kHz mono
        guard let targetFormat = AVAudioFormat(
            commonFormat: .pcmFormatFloat32,
            sampleRate: 16000.0,
            channels: 1,
            interleaved: false
        ) else {
            throw AppError.transcriptionFailed(underlying: "Failed to create target format")
        }

        guard let converter = AVAudioConverter(from: format, to: targetFormat) else {
            throw AppError.transcriptionFailed(underlying: "Failed to create audio converter")
        }

        let targetFrameCount = AVAudioFrameCount(Double(frameCount) * 16000.0 / format.sampleRate)
        guard let convertedBuffer = AVAudioPCMBuffer(pcmFormat: targetFormat, frameCapacity: targetFrameCount) else {
            throw AppError.transcriptionFailed(underlying: "Failed to create converted buffer")
        }

        var conversionError: NSError?
        converter.convert(to: convertedBuffer, error: &conversionError) { _, outStatus in
            outStatus.pointee = .haveData
            return buffer
        }

        if let error = conversionError {
            throw AppError.transcriptionFailed(underlying: "Audio conversion failed: \(error.localizedDescription)")
        }

        guard let channelData = convertedBuffer.floatChannelData?[0] else {
            throw AppError.transcriptionFailed(underlying: "No float channel data after conversion")
        }

        return Array(UnsafeBufferPointer(start: channelData, count: Int(convertedBuffer.frameLength)))
    }
}

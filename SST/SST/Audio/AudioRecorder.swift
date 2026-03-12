@preconcurrency import AVFoundation
import Foundation
import os.log

private let logger = Logger(subsystem: "com.sst.app", category: "AudioRecorder")

// MARK: - Audio Recorder

@MainActor
final class AudioRecorder {
    private var audioEngine: AVAudioEngine?
    private var outputFile: AVAudioFile?
    private var currentFileURL: URL?
    private var recordingStartTime: Date?
    private var currentAudioLevel: Float = 0.0

    private let targetSampleRate: Double = 16000.0
    private let minimumDuration: TimeInterval = 0.3

    init() {
        cleanupOldTempFiles()
    }

    // MARK: - Recording Control

    func startRecording() throws -> URL {
        // Guard against double-start: reject, don't auto-fix
        guard audioEngine == nil else {
            logger.error("[Audio] startRecording called while already recording - rejected")
            throw AppError.recordingFailed(underlying: "이미 녹음 중입니다")
        }

        let fileURL = generateTempFileURL()

        let engine = AVAudioEngine()
        let inputNode = engine.inputNode
        let inputFormat = inputNode.outputFormat(forBus: 0)

        // Target format: 16kHz, mono, Float32 (whisper.cpp compatible)
        guard let recordingFormat = AVAudioFormat(
            commonFormat: .pcmFormatFloat32,
            sampleRate: targetSampleRate,
            channels: 1,
            interleaved: false
        ) else {
            throw AppError.audioFileCreationFailed
        }

        guard let converter = AVAudioConverter(from: inputFormat, to: recordingFormat) else {
            throw AppError.audioFileCreationFailed
        }

        do {
            outputFile = try AVAudioFile(
                forWriting: fileURL,
                settings: recordingFormat.settings,
                commonFormat: .pcmFormatFloat32,
                interleaved: false
            )
        } catch {
            logger.error("Failed to create audio file: \(error.localizedDescription)")
            throw AppError.audioFileCreationFailed
        }

        inputNode.installTap(onBus: 0, bufferSize: 4096, format: inputFormat) { [weak self] buffer, _ in
            guard let self = self, let outputFile = self.outputFile else { return }

            // Update audio level for UI visualization
            self.updateAudioLevel(buffer: buffer)

            // Convert to target format
            let frameCount = AVAudioFrameCount(
                Double(buffer.frameLength) * self.targetSampleRate / inputFormat.sampleRate
            )
            guard frameCount > 0 else { return }

            guard let convertedBuffer = AVAudioPCMBuffer(
                pcmFormat: recordingFormat,
                frameCapacity: frameCount
            ) else { return }

            var conversionError: NSError?
            let inputBlock: AVAudioConverterInputBlock = { _, outStatus in
                outStatus.pointee = .haveData
                return buffer
            }

            converter.convert(to: convertedBuffer, error: &conversionError, withInputFrom: inputBlock)

            if conversionError == nil, convertedBuffer.frameLength > 0 {
                do {
                    try outputFile.write(from: convertedBuffer)
                } catch {
                    logger.error("Failed to write audio buffer: \(error.localizedDescription)")
                }
            }
        }

        do {
            engine.prepare()
            try engine.start()
        } catch {
            inputNode.removeTap(onBus: 0)
            logger.error("Failed to start audio engine: \(error.localizedDescription)")
            throw AppError.recordingFailed(underlying: error.localizedDescription)
        }

        audioEngine = engine
        currentFileURL = fileURL
        recordingStartTime = Date()
        currentAudioLevel = 0.0

        logger.info("Recording started: \(fileURL.lastPathComponent)")
        return fileURL
    }

    func stopRecording() -> RecordingInfo? {
        guard let engine = audioEngine,
              let fileURL = currentFileURL,
              let startTime = recordingStartTime else {
            return nil
        }

        let endTime = Date()

        engine.inputNode.removeTap(onBus: 0)
        engine.stop()

        outputFile = nil
        audioEngine = nil
        currentFileURL = nil
        recordingStartTime = nil
        currentAudioLevel = 0.0

        let info = RecordingInfo(fileURL: fileURL, startTime: startTime, endTime: endTime)

        // Filter recordings shorter than minimum duration
        if info.duration < minimumDuration {
            logger.info("Recording too short (\(String(format: "%.1f", info.duration))s), discarding")
            try? FileManager.default.removeItem(at: fileURL)
            return nil
        }

        logger.info("Recording stopped: \(String(format: "%.1f", info.duration))s")
        return info
    }

    // MARK: - Audio Level

    func currentLevel() -> Float {
        return currentAudioLevel
    }

    private nonisolated func updateAudioLevel(buffer: AVAudioPCMBuffer) {
        guard let channelData = buffer.floatChannelData?[0] else { return }
        let frameLength = Int(buffer.frameLength)
        guard frameLength > 0 else { return }

        var sum: Float = 0.0
        for i in 0..<frameLength {
            sum += abs(channelData[i])
        }
        let average = sum / Float(frameLength)
        // Normalize to 0.0-1.0 range with some amplification
        let normalizedLevel = min(average * 5.0, 1.0)

        Task { @MainActor [weak self] in
            self?.currentAudioLevel = normalizedLevel
        }
    }

    // MARK: - Temp File Management

    private func generateTempFileURL() -> URL {
        let timestamp = ISO8601DateFormatter().string(from: Date())
            .replacingOccurrences(of: ":", with: "-")
        let fileName = "sst_recording_\(timestamp).wav"
        return FileManager.default.temporaryDirectory.appendingPathComponent(fileName)
    }

    private func cleanupOldTempFiles() {
        let tempDir = FileManager.default.temporaryDirectory
        do {
            let files = try FileManager.default.contentsOfDirectory(
                at: tempDir,
                includingPropertiesForKeys: [.creationDateKey],
                options: .skipsHiddenFiles
            )
            let sstFiles = files.filter { $0.lastPathComponent.hasPrefix("sst_recording_") }
            for file in sstFiles {
                try FileManager.default.removeItem(at: file)
                logger.debug("Cleaned up temp file: \(file.lastPathComponent)")
            }
            if !sstFiles.isEmpty {
                logger.info("Cleaned up \(sstFiles.count) old temp files")
            }
        } catch {
            logger.warning("Failed to cleanup temp files: \(error.localizedDescription)")
        }
    }
}

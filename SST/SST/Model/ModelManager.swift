import Foundation
import os.log

private let logger = Logger(subsystem: "com.sst.app", category: "ModelManager")

// MARK: - Model Spec

struct ModelSpec: Sendable {
    let id: String
    let displayName: String
    let fileName: String
    let downloadURL: URL
    let fileSizeMB: Int
    let isRecommended: Bool

    static let base = ModelSpec(
        id: "ggml-base",
        displayName: "Base (141MB)",
        fileName: "ggml-base.bin",
        downloadURL: URL(string: "https://huggingface.co/ggerganov/whisper.cpp/resolve/main/ggml-base.bin")!,
        fileSizeMB: 141,
        isRecommended: true
    )

    static let tiny = ModelSpec(
        id: "ggml-tiny",
        displayName: "Tiny (75MB)",
        fileName: "ggml-tiny.bin",
        downloadURL: URL(string: "https://huggingface.co/ggerganov/whisper.cpp/resolve/main/ggml-tiny.bin")!,
        fileSizeMB: 75,
        isRecommended: false
    )

    static let small = ModelSpec(
        id: "ggml-small",
        displayName: "Small (461MB)",
        fileName: "ggml-small.bin",
        downloadURL: URL(string: "https://huggingface.co/ggerganov/whisper.cpp/resolve/main/ggml-small.bin")!,
        fileSizeMB: 461,
        isRecommended: false
    )
}

// MARK: - Model State

enum ModelState: Sendable {
    case notFound
    case downloading(progress: Double)
    case ready(path: String)
    case error(String)
}

// MARK: - Model Manager

@MainActor
final class ModelManager {
    private(set) var state: ModelState = .notFound
    private(set) var currentModelPath: URL?
    private var downloadTask: URLSessionDownloadTask?

    private let modelsDirectory: URL

    init() {
        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        modelsDirectory = appSupport.appendingPathComponent("SST/Models", isDirectory: true)

        // Create models directory if needed
        try? FileManager.default.createDirectory(at: modelsDirectory, withIntermediateDirectories: true)

        logger.info("[Model] models directory: \(self.modelsDirectory.path)")
    }

    // MARK: - Model Discovery

    func findBestAvailableModel() -> (ModelSpec, URL)? {
        // Prefer larger models for better quality: small > base > tiny
        for spec in [ModelSpec.small, .base, .tiny] {
            if let url = findModel(spec: spec) {
                return (spec, url)
            }
        }
        return nil
    }

    func findModel(spec: ModelSpec = .base) -> URL? {
        // Check models directory
        let modelPath = modelsDirectory.appendingPathComponent(spec.fileName)
        if FileManager.default.fileExists(atPath: modelPath.path) {
            let fileSize = (try? FileManager.default.attributesOfItem(atPath: modelPath.path)[.size] as? Int64) ?? 0
            logger.info("[Model] found \(spec.id) at \(modelPath.path) (\(fileSize / 1_000_000)MB)")
            return modelPath
        }

        // Check common manual download locations
        let homeDir = FileManager.default.homeDirectoryForCurrentUser
        let searchPaths = [
            homeDir.appendingPathComponent("Downloads/\(spec.fileName)"),
            homeDir.appendingPathComponent(".cache/whisper/\(spec.fileName)"),
            homeDir.appendingPathComponent("Models/\(spec.fileName)"),
        ]

        for path in searchPaths {
            if FileManager.default.fileExists(atPath: path.path) {
                logger.info("[Model] found \(spec.id) at alternate path: \(path.path)")
                return path
            }
        }

        logger.info("[Model] \(spec.id) not found in any known location")
        return nil
    }

    private(set) var activeModelSpec: ModelSpec?

    func loadModel(spec: ModelSpec = .base) -> Bool {
        if let path = findModel(spec: spec) {
            currentModelPath = path
            activeModelSpec = spec
            state = .ready(path: path.path)
            logger.info("[Model] loaded: \(spec.id) from \(path.path)")
            return true
        }

        state = .notFound
        return false
    }

    func loadBestAvailableModel() -> Bool {
        if let (spec, url) = findBestAvailableModel() {
            currentModelPath = url
            activeModelSpec = spec
            state = .ready(path: url.path)
            logger.info("[Model] best available: \(spec.id) from \(url.path)")
            return true
        }

        state = .notFound
        return false
    }

    // MARK: - Manual Path

    func setManualModelPath(_ url: URL) -> Bool {
        guard FileManager.default.fileExists(atPath: url.path) else {
            logger.error("[Model] manual path does not exist: \(url.path)")
            state = .error("파일을 찾을 수 없습니다: \(url.lastPathComponent)")
            return false
        }

        // Verify it looks like a valid model file
        let fileSize = (try? FileManager.default.attributesOfItem(atPath: url.path)[.size] as? Int64) ?? 0
        guard fileSize > 10_000_000 else { // At least 10MB
            logger.error("[Model] file too small to be a valid model: \(fileSize) bytes")
            state = .error("유효한 모델 파일이 아닙니다 (크기 너무 작음)")
            return false
        }

        currentModelPath = url
        state = .ready(path: url.path)
        logger.info("[Model] manual model path set: \(url.path) (\(fileSize / 1_000_000)MB)")
        return true
    }

    // MARK: - Download

    func downloadModel(spec: ModelSpec = .base) async throws -> URL {
        state = .downloading(progress: 0)
        logger.info("[Model] starting download: \(spec.id) from \(spec.downloadURL)")

        let destinationURL = modelsDirectory.appendingPathComponent(spec.fileName)

        let (tempURL, response) = try await URLSession.shared.download(from: spec.downloadURL)

        guard let httpResponse = response as? HTTPURLResponse, httpResponse.statusCode == 200 else {
            let statusCode = (response as? HTTPURLResponse)?.statusCode ?? -1
            logger.error("[Model] download failed: HTTP \(statusCode)")
            state = .error("다운로드 실패 (HTTP \(statusCode))")
            throw AppError.modelDownloadFailed(reason: "HTTP \(statusCode)")
        }

        // Move to models directory
        try? FileManager.default.removeItem(at: destinationURL)
        try FileManager.default.moveItem(at: tempURL, to: destinationURL)

        let fileSize = (try? FileManager.default.attributesOfItem(atPath: destinationURL.path)[.size] as? Int64) ?? 0
        logger.info("[Model] download complete: \(destinationURL.path) (\(fileSize / 1_000_000)MB)")

        currentModelPath = destinationURL
        state = .ready(path: destinationURL.path)
        return destinationURL
    }

    func cancelDownload() {
        downloadTask?.cancel()
        downloadTask = nil
        state = .notFound
        logger.info("[Model] download cancelled")
    }
}

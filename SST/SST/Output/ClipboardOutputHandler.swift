import AppKit
import Foundation
import os.log

private let logger = Logger(subsystem: "com.sst.app", category: "ClipboardOutputHandler")

// MARK: - Clipboard Output Handler

final class ClipboardOutputHandler: OutputHandler, @unchecked Sendable {
    let handlerID: String = "clipboard"
    let displayName: String = "클립보드 복사"
    let requiresAccessibility: Bool = false

    func deliver(text: String) async -> OutputResult {
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        let success = pasteboard.setString(text, forType: .string)

        if success {
            logger.info("Text copied to clipboard (\(text.count) characters)")
            return OutputResult(
                success: true,
                handlerID: handlerID
            )
        } else {
            logger.error("Failed to copy text to clipboard")
            return OutputResult(
                success: false,
                handlerID: handlerID,
                failureReason: .clipboardLocked,
                fallbackAvailable: false
            )
        }
    }
}

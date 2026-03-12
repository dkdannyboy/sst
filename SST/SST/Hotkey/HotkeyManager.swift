import AppKit
import ApplicationServices
import Foundation
import os.log

private let logger = Logger(subsystem: "com.sst.app", category: "HotkeyManager")

// MARK: - Hotkey Manager

@MainActor
final class HotkeyManager {
    private var globalMonitor: Any?
    private var localMonitor: Any?
    private var onHotkeyPressed: (() -> Void)?

    // Command + Option + S
    private nonisolated(unsafe) static let requiredModifiers: NSEvent.ModifierFlags = [.command, .option]
    private nonisolated(unsafe) static let keyCode: UInt16 = 1 // S

    nonisolated deinit {
        // Note: unregister() is called from teardown() before dealloc
    }

    // MARK: - Accessibility Check

    static func isAccessibilityGranted() -> Bool {
        return AXIsProcessTrusted()
    }

    static func requestAccessibilityPermission() -> Bool {
        let options = [kAXTrustedCheckOptionPrompt.takeUnretainedValue(): true] as CFDictionary
        return AXIsProcessTrustedWithOptions(options)
    }

    // MARK: - Registration

    @discardableResult
    func register(onPressed: @escaping () -> Void) -> Bool {
        // Prevent double registration
        if globalMonitor != nil || localMonitor != nil {
            logger.warning("[Hotkey] already registered, unregistering first")
            unregister()
        }

        // Check accessibility permission
        guard Self.isAccessibilityGranted() else {
            logger.error("[Hotkey] accessibility permission not granted")
            return false
        }

        onHotkeyPressed = onPressed

        // Global monitor: catches events when OTHER apps are focused
        globalMonitor = NSEvent.addGlobalMonitorForEvents(matching: .keyDown) { [weak self] event in
            self?.handleKeyEvent(event)
        }

        // Local monitor: catches events when THIS app is focused
        localMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            self?.handleKeyEvent(event)
            return event
        }

        if globalMonitor != nil {
            logger.info("[Hotkey] registered: Command + Option + S (NSEvent monitor)")
            return true
        } else {
            logger.error("[Hotkey] failed to install global event monitor")
            unregister()
            return false
        }
    }

    func unregister() {
        if let globalMonitor = globalMonitor {
            NSEvent.removeMonitor(globalMonitor)
            self.globalMonitor = nil
            logger.info("[Hotkey] global monitor removed")
        }

        if let localMonitor = localMonitor {
            NSEvent.removeMonitor(localMonitor)
            self.localMonitor = nil
        }

        onHotkeyPressed = nil
    }

    // MARK: - Event Handling

    private nonisolated func handleKeyEvent(_ event: NSEvent) {
        // Check keyCode matches Space
        guard event.keyCode == Self.keyCode else { return }

        // Check exact modifier flags (mask out non-device flags)
        let flags = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
        guard flags == Self.requiredModifiers else { return }

        logger.info("[Hotkey] Command + Option + S detected")

        Task { @MainActor [weak self] in
            self?.onHotkeyPressed?()
        }
    }
}

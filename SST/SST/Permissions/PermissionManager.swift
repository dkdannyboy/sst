import AppKit
import ApplicationServices
import AVFoundation
import Observation
import os.log

private let logger = Logger(subsystem: "com.sst.app", category: "PermissionManager")

// MARK: - Permission Manager

@Observable
@MainActor
final class PermissionManager {
    private(set) var microphoneGranted: Bool = false
    private(set) var accessibilityGranted: Bool = false

    var allPermissionsGranted: Bool {
        microphoneGranted
    }

    init() {
        checkCurrentStatus()
    }

    // MARK: - Status Check

    func checkCurrentStatus() {
        microphoneGranted = AVCaptureDevice.authorizationStatus(for: .audio) == .authorized
        accessibilityGranted = AXIsProcessTrusted()
        logger.info("[Permission] microphone: \(self.microphoneGranted ? "granted" : "not granted"), accessibility: \(self.accessibilityGranted ? "granted" : "not granted")")
    }

    // MARK: - Request Permissions

    func requestAllPermissions() async -> Bool {
        let granted = await requestMicrophonePermission()

        await MainActor.run {
            self.microphoneGranted = granted
        }

        logger.info("[Permission] microphone request result: \(granted)")
        return granted
    }

    // MARK: - Accessibility Permission

    func ensureAccessibilityPermission() -> Bool {
        if AXIsProcessTrusted() {
            accessibilityGranted = true
            return true
        }

        // Prompt user with system dialog
        let options = [kAXTrustedCheckOptionPrompt.takeUnretainedValue(): true] as CFDictionary
        let granted = AXIsProcessTrustedWithOptions(options)
        accessibilityGranted = granted
        logger.info("[Permission] accessibility prompt shown, current status: \(granted)")
        return granted
    }

    // MARK: - Microphone Permission

    private func requestMicrophonePermission() async -> Bool {
        let currentStatus = AVCaptureDevice.authorizationStatus(for: .audio)
        switch currentStatus {
        case .authorized:
            return true
        case .notDetermined:
            return await AVCaptureDevice.requestAccess(for: .audio)
        case .denied, .restricted:
            return false
        @unknown default:
            return false
        }
    }

    // MARK: - Open System Preferences

    func openSystemPreferences() {
        guard let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Microphone") else {
            return
        }
        NSWorkspace.shared.open(url)
        logger.info("[Permission] opened system preferences for microphone")
    }

    func openAccessibilityPreferences() {
        guard let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") else {
            return
        }
        NSWorkspace.shared.open(url)
        logger.info("[Permission] opened system preferences for accessibility")
    }
}

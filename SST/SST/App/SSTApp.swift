import SwiftUI

// MARK: - SST App Entry Point

@main
struct SSTApp: App {
    @NSApplicationDelegateAdaptor(SSTAppDelegate.self) var appDelegate

    var body: some Scene {
        MenuBarExtra {
            MenuBarView(coordinator: appDelegate.coordinator)
        } label: {
            Image(systemName: appDelegate.coordinator.appState.phase == .recording
                  ? "waveform.circle.fill"
                  : "waveform.circle")
        }
        .menuBarExtraStyle(.window)
    }
}

// MARK: - App Delegate

@MainActor
final class SSTAppDelegate: NSObject, NSApplicationDelegate {
    let coordinator = AppCoordinator()

    nonisolated func applicationDidFinishLaunching(_ notification: Notification) {
        Task { @MainActor in
            await coordinator.setup()
        }
    }

    nonisolated func applicationWillTerminate(_ notification: Notification) {
        Task { @MainActor in
            await coordinator.teardown()
        }
    }
}

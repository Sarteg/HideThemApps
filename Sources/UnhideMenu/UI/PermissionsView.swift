import SwiftUI
import ApplicationServices
import AppKit

struct PermissionsView: View {
    @Environment(MenuBarItemManager.self) private var manager
    @State private var pollTimer: Timer?

    var body: some View {
        VStack(spacing: 16) {
            Image(systemName: "lock.shield")
                .font(.system(size: 48))
                .foregroundStyle(.secondary)

            Text("Accessibility Access Required")
                .font(.headline)

            Text("UnhideMenu needs Accessibility access to manage other apps' menu bar icons.")
                .font(.caption)
                .multilineTextAlignment(.center)
                .foregroundStyle(.secondary)

            Button("Open System Settings") {
                openAccessibilitySettings()
            }
            .buttonStyle(.borderedProminent)
        }
        .padding(24)
        .frame(width: 300)
        .onAppear {
            // Prompt immediately so user is taken straight to the right pane
            openAccessibilitySettings()
            startPolling()
        }
        .onDisappear { stopPolling() }
    }

    private func openAccessibilitySettings() {
        let opts = ["AXTrustedCheckOptionPrompt": true] as CFDictionary
        AXIsProcessTrustedWithOptions(opts)
    }

    private func startPolling() {
        guard pollTimer == nil else { return }
        pollTimer = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { _ in
            guard AXIsProcessTrusted() else { return }
            MainActor.assumeIsolated {
                stopPolling()
                manager.isAccessibilityGranted = true
                manager.scanAllApps()
            }
        }
    }

    private func stopPolling() {
        pollTimer?.invalidate()
        pollTimer = nil
    }
}

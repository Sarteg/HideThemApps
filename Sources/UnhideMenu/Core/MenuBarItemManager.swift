import Foundation
import AppKit
import Observation

@MainActor
@Observable
final class MenuBarItemManager {
    var discoveredItems: [MenuBarItem] = []
    var isCollapsed: Bool = false
    var isAccessibilityGranted: Bool = false
    var isScanning: Bool = false

    let collapseManager = CollapseManager()
    private let accessibilityService = AccessibilityService()
    private var pollingTask: Task<Void, Never>?
    private var appLaunchObserver: NSObjectProtocol?
    private var appTerminateObserver: NSObjectProtocol?

    // MARK: - Setup

    func setup() {
        collapseManager.setup()
    }

    // MARK: - Collapse / Expand

    func collapse() {
        isCollapsed = true
        collapseManager.collapse()
    }

    func expand() {
        isCollapsed = false
        collapseManager.expand()
    }

    func toggle() {
        isCollapsed ? expand() : collapse()
    }

    // MARK: - Scanning

    func scanAllApps() {
        guard !isScanning else { return }
        isScanning = true

        Task { @MainActor [weak self] in
            guard let self else { return }
            defer { self.isScanning = false }

            let wasCollapsed = self.isCollapsed

            // Always scan in expanded state so AX positions are real screen coords.
            // If collapsed, icons are off-screen and their positions are unreliable.
            if wasCollapsed {
                self.collapseManager.expand()
                // Give the status bar one run-loop cycle to re-layout
                try? await Task.sleep(for: .milliseconds(150))
            }

            self.discoveredItems = self.accessibilityService.discoverAllItems()

            if wasCollapsed {
                self.collapseManager.collapse()
            }
        }
    }

    // Items visually to the left of the separator (in the hidden zone)
    var hiddenZoneItems: [MenuBarItem] {
        guard let sepX = collapseManager.stableSeparatorX else { return [] }
        return discoveredItems.filter { $0.axPositionX < sepX }
    }

    // Items to the right of the separator (always visible)
    var visibleZoneItems: [MenuBarItem] {
        guard let sepX = collapseManager.stableSeparatorX else { return discoveredItems }
        return discoveredItems.filter { $0.axPositionX >= sepX }
    }

    // MARK: - Polling (re-apply collapse after sleep/wake)

    func startPolling() {
        pollingTask = Task { @MainActor [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(3))
                guard let self, self.isCollapsed else { continue }
                self.collapseManager.collapse()
            }
        }
    }

    // MARK: - App lifecycle observation

    func startObservingAppChanges() {
        let center = NSWorkspace.shared.notificationCenter

        appLaunchObserver = center.addObserver(
            forName: NSWorkspace.didLaunchApplicationNotification,
            object: nil, queue: .main
        ) { [weak self] _ in
            guard let self else { return }
            MainActor.assumeIsolated { self.scheduleReScan() }
        }

        appTerminateObserver = center.addObserver(
            forName: NSWorkspace.didTerminateApplicationNotification,
            object: nil, queue: .main
        ) { [weak self] _ in
            guard let self else { return }
            MainActor.assumeIsolated { self.scheduleReScan() }
        }
    }

    private func scheduleReScan() {
        Task { @MainActor [weak self] in
            try? await Task.sleep(for: .seconds(1))
            self?.scanAllApps()
        }
    }

    func stopAll() {
        pollingTask?.cancel()
        pollingTask = nil
        if let obs = appLaunchObserver   { NSWorkspace.shared.notificationCenter.removeObserver(obs) }
        if let obs = appTerminateObserver { NSWorkspace.shared.notificationCenter.removeObserver(obs) }
    }
}

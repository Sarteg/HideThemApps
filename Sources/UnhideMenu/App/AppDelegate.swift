import AppKit
import SwiftUI
import ApplicationServices

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    let manager = MenuBarItemManager()

    private var popoverItem: NSStatusItem?
    private var popover: NSPopover?
    private var clickMonitor: Any?
    private var axPollTimer: Timer?

    func applicationWillFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
        // Explicitly set the app icon so TCC and App Switcher always show the correct one
        if let url  = Bundle.main.url(forResource: "AppIcon", withExtension: "icns"),
           let icon = NSImage(contentsOf: url) {
            NSApp.applicationIconImage = icon
        }
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        setupPopoverStatusItem()
        manager.setup()

        if AXIsProcessTrusted() {
            manager.isAccessibilityGranted = true
            manager.scanAllApps()
        } else {
            startAccessibilityPolling()
        }

        manager.startPolling()
        manager.startObservingAppChanges()
        observeCollapseState()
    }

    // MARK: - Accessibility polling (app-level, survives popover closing)

    private func startAccessibilityPolling() {
        axPollTimer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] timer in
            guard AXIsProcessTrusted() else { return }
            timer.invalidate()
            Task { @MainActor [weak self] in
                guard let self else { return }
                self.axPollTimer = nil
                self.manager.isAccessibilityGranted = true
                self.manager.scanAllApps()
            }
        }
    }

    // MARK: - Status item + popover

    private func setupPopoverStatusItem() {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        item.button?.image = eyeImage(open: true)
        item.button?.action = #selector(togglePopover(_:))
        item.button?.target = self
        popoverItem = item

        let p = NSPopover()
        p.contentSize = NSSize(width: 320, height: 500)
        p.behavior = .transient
        p.contentViewController = NSHostingController(
            rootView: PopoverContentView().environment(manager)
        )
        popover = p
    }

    @objc private func togglePopover(_ sender: NSStatusBarButton) {
        guard let p = popover, let btn = popoverItem?.button else { return }
        if p.isShown {
            closePopover()
        } else {
            p.show(relativeTo: btn.bounds, of: btn, preferredEdge: .minY)
            NSApp.activate(ignoringOtherApps: true)
            startDismissMonitors()
        }
    }

    func closePopover() {
        popover?.performClose(nil)
        stopDismissMonitors()
    }

    // MARK: - Dismiss monitors (global clicks + menu tracking + app resign)

    private func startDismissMonitors() {
        // 1. Any click outside our process (e.g. on other app windows)
        clickMonitor = NSEvent.addGlobalMonitorForEvents(
            matching: [.leftMouseDown, .rightMouseDown]
        ) { [weak self] _ in
            DispatchQueue.main.async { self?.closePopover() }
        }

        // 2. Any NSMenu begins tracking (system status items like Battery, WiFi)
        NotificationCenter.default.addObserver(
            self, selector: #selector(onMenuBeganTracking),
            name: NSMenu.didBeginTrackingNotification, object: nil
        )

        // 3. Our app loses focus entirely (another windowed app comes front)
        NotificationCenter.default.addObserver(
            self, selector: #selector(onAppResignedActive),
            name: NSApplication.didResignActiveNotification, object: nil
        )
    }

    private func stopDismissMonitors() {
        if let m = clickMonitor { NSEvent.removeMonitor(m) }
        clickMonitor = nil
        NotificationCenter.default.removeObserver(self, name: NSMenu.didBeginTrackingNotification, object: nil)
        NotificationCenter.default.removeObserver(self, name: NSApplication.didResignActiveNotification, object: nil)
    }

    @objc private func onMenuBeganTracking(_ note: Notification) {
        // Ignore our own menus (the popover's content)
        if let menu = note.object as? NSMenu,
           menu == NSApp.mainMenu { return }
        closePopover()
    }

    @objc private func onAppResignedActive(_ note: Notification) {
        closePopover()
    }

    // MARK: - Dynamic eye icon

    private func observeCollapseState() {
        withObservationTracking {
            _ = manager.isCollapsed
        } onChange: { [weak self] in
            Task { @MainActor [weak self] in
                guard let self else { return }
                self.updateEyeIcon()
                self.observeCollapseState()
            }
        }
    }

    func updateEyeIcon() {
        popoverItem?.button?.image = eyeImage(open: !manager.isCollapsed)
    }

    private func eyeImage(open: Bool) -> NSImage {
        let cfg = NSImage.SymbolConfiguration(pointSize: 13, weight: .regular)
        let name = open ? "eye" : "eye.slash"
        let img = NSImage(systemSymbolName: name, accessibilityDescription: nil)?
            .withSymbolConfiguration(cfg) ?? NSImage()
        img.isTemplate = true
        return img
    }
}

import AppKit

@MainActor
final class OverlayManager {
    // Windows are never closed — only shown/hidden. Avoids autorelease-pool
    // use-after-free that occurs when AppKit releases window internals during drain.
    private var windows: [UUID: NSWindow] = [:]

    func cover(itemID: UUID, cgBounds: CGRect) {
        guard let screen = NSScreen.main else { return }
        let frame = CGRect(x: cgBounds.minX,
                           y: screen.frame.height - cgBounds.maxY,
                           width: cgBounds.width,
                           height: cgBounds.height)
        let win = windows[itemID] ?? {
            let w = makeWindow()
            windows[itemID] = w
            return w
        }()
        win.setFrame(frame, display: false)
        win.orderFrontRegardless()
    }

    func uncover(itemID: UUID) {
        windows[itemID]?.orderOut(nil)
    }

    func uncoverAll() {
        windows.values.forEach { $0.orderOut(nil) }
        windows.removeAll()
    }

    func isActive(itemID: UUID) -> Bool {
        windows[itemID]?.isVisible == true
    }

    // MARK: - Private

    private func makeWindow() -> NSWindow {
        let win = NSWindow(
            contentRect: .zero,
            styleMask: .borderless,
            backing: .buffered,
            defer: true
        )
        win.level             = NSWindow.Level(rawValue: NSWindow.Level.statusBar.rawValue + 1)
        win.animationBehavior = .none
        win.isOpaque          = true
        win.hasShadow         = false
        win.ignoresMouseEvents = true
        win.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle]

        let fill = NSView()
        fill.wantsLayer = true
        fill.layer?.backgroundColor = menuBarColor().cgColor
        win.contentView = fill
        return win
    }

    private func menuBarColor() -> NSColor {
        let dark = NSApp.effectiveAppearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
        return dark ? NSColor(white: 0.18, alpha: 1) : NSColor(white: 0.88, alpha: 1)
    }
}

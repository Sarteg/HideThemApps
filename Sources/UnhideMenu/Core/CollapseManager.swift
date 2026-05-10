import AppKit

@MainActor
final class CollapseManager {
    private var separatorItem: NSStatusItem?
    private(set) var isCollapsed = false
    // Recorded in expanded state so filtering stays correct when collapsed
    private(set) var stableSeparatorX: CGFloat?

    private static let collapseWidth: CGFloat = 5000
    private static let markerWidth:   CGFloat = 16
    private static let saveName = "com.hidethemapps.separator"

    func setup() {
        let item = NSStatusBar.system.statusItem(withLength: Self.markerWidth)
        item.autosaveName = Self.saveName
        if let btn = item.button {
            btn.image    = markerImage()
            btn.toolTip  = "HideThemApps — Cmd+drag to reposition"
            btn.isEnabled = false
        }
        separatorItem = item
        // Give the status bar a moment to position the item before reading its X
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { [weak self] in
            self?.stableSeparatorX = self?.currentSeparatorX
        }
    }

    func collapse() {
        stableSeparatorX = currentSeparatorX   // snapshot position before expanding
        isCollapsed = true
        separatorItem?.length        = Self.collapseWidth
        separatorItem?.button?.image = nil
    }

    func expand() {
        isCollapsed = false
        separatorItem?.length        = Self.markerWidth
        separatorItem?.button?.image = markerImage()
        // Refresh position after shrinking
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) { [weak self] in
            self?.stableSeparatorX = self?.currentSeparatorX
        }
    }

    func toggle() { isCollapsed ? expand() : collapse() }

    // X position of the separator's left edge in screen coordinates.
    // Only reliable in expanded state — use stableSeparatorX for filtering.
    private var currentSeparatorX: CGFloat? {
        separatorItem?.button?.window?.frame.origin.x
    }

    private func markerImage() -> NSImage {
        let img = NSImage(size: CGSize(width: Self.markerWidth, height: 18), flipped: false) { _ in
            NSColor.secondaryLabelColor.withAlphaComponent(0.5).setFill()
            NSBezierPath(roundedRect: CGRect(x: 5, y: 2, width: 4, height: 14),
                         xRadius: 2, yRadius: 2).fill()
            return true
        }
        img.isTemplate = true
        return img
    }
}

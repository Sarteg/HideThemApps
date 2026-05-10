import Foundation
import AppKit
import ApplicationServices
import CoreGraphics

@MainActor
final class AccessibilityService {

    private let overlay = OverlayManager()

    func isPermissionGranted() -> Bool { AXIsProcessTrusted() }

    func requestPermission() {
        AXIsProcessTrustedWithOptions(["AXTrustedCheckOptionPrompt": true] as CFDictionary)
    }

    // MARK: - Discovery

    func discoverAllItems() -> [MenuBarItem] {
        let statusWindows = snapshotStatusWindows()
        var items: [MenuBarItem] = []
        let selfPID = Int32(ProcessInfo.processInfo.processIdentifier)

        for app in NSWorkspace.shared.runningApplications {
            let pid = app.processIdentifier
            guard pid != selfPID, app.activationPolicy != .prohibited else { continue }

            let appEl = AXUIElementCreateApplication(pid)
            var extrasRef: CFTypeRef?
            guard AXUIElementCopyAttributeValue(appEl, "AXExtrasMenuBar" as CFString, &extrasRef) == .success,
                  let extras = extrasRef else { continue }

            var childRef: CFTypeRef?
            guard AXUIElementCopyAttributeValue(extras as! AXUIElement, kAXChildrenAttribute as CFString, &childRef) == .success,
                  let cfArr = childRef else { continue }
            let children = axElements(from: cfArr as! CFArray)

            for (index, child) in children.enumerated() {
                guard let frame = readFrame(from: child), frame.origin.x > 10 else { continue }

                let posX = frame.origin.x
                guard let win = statusWindows.first(where: { posX >= $0.minX - 5 && posX <= $0.maxX + 5 }) else { continue }

                let name = bestName(for: child, app: app, pid: pid)
                let icon = bestIcon(for: child, app: app, pid: pid)
                let size = frame.size.width > 0 ? frame.size : CGSize(width: 22, height: 22)

                items.append(MenuBarItem(
                    id: UUID(),
                    bundleIdentifier: app.bundleIdentifier,
                    localizedName: name,
                    icon: icon,
                    processIdentifier: pid,
                    axElementIndex: index,
                    axPositionX: posX,
                    cgWindowID: win.cgWindowID,
                    originalSize: size,
                    isHidden: false
                ))
            }
        }
        return items
    }

    // MARK: - Hide / Show

    func hide(_ item: MenuBarItem) {
        let el = perAppElement(for: item)
        var log = "hide '\(item.localizedName)' pid=\(item.processIdentifier) x=\(Int(item.axPositionX))\n"

        // Strategy 1: AX size → zero on per-app element
        if let el {
            var settable: DarwinBoolean = false
            AXUIElementIsAttributeSettable(el, kAXSizeAttribute as CFString, &settable)
            log += "  AXSize settable=\(settable.boolValue)\n"
            if settable.boolValue {
                var zero = CGSize.zero
                if let v = AXValueCreate(.cgSize, &zero) {
                    let err = AXUIElementSetAttributeValue(el, kAXSizeAttribute as CFString, v)
                    log += "  AXSize=0 result=\(err.rawValue)\n"
                    if err == .success { writeDebug(log); return }
                }
            }
            // Strategy 2: AX hidden attribute
            var settable2: DarwinBoolean = false
            AXUIElementIsAttributeSettable(el, kAXHiddenAttribute as CFString, &settable2)
            log += "  AXHidden settable=\(settable2.boolValue)\n"
            if settable2.boolValue {
                let err2 = AXUIElementSetAttributeValue(el, kAXHiddenAttribute as CFString, kCFBooleanTrue)
                log += "  AXHidden=true result=\(err2.rawValue)\n"
                if err2 == .success { writeDebug(log); return }
            }
        }

        // Strategy 3: overlay
        if let bounds = resolveWindowBounds(for: item) {
            log += "  falling back to overlay\n"
            overlay.cover(itemID: item.id, cgBounds: bounds)
        }
        writeDebug(log)
    }

    func show(_ item: MenuBarItem) {
        // Undo AX hiding
        if let el = perAppElement(for: item) {
            var orig = item.originalSize
            if let v = AXValueCreate(.cgSize, &orig) {
                AXUIElementSetAttributeValue(el, kAXSizeAttribute as CFString, v)
            }
            AXUIElementSetAttributeValue(el, kAXHiddenAttribute as CFString, kCFBooleanFalse)
        }
        overlay.uncover(itemID: item.id)
    }

    func clearOverlays() {
        overlay.uncoverAll()
    }

    func reapplyHide(_ item: MenuBarItem) {
        // Try AX first
        if let el = perAppElement(for: item) {
            var settable: DarwinBoolean = false
            AXUIElementIsAttributeSettable(el, kAXSizeAttribute as CFString, &settable)
            if settable.boolValue {
                var zero = CGSize.zero
                if let v = AXValueCreate(.cgSize, &zero) {
                    let err = AXUIElementSetAttributeValue(el, kAXSizeAttribute as CFString, v)
                    if err == .success { return }
                }
            }
            AXUIElementSetAttributeValue(el, kAXHiddenAttribute as CFString, kCFBooleanTrue)
        }
        // Ensure overlay is still up
        if !overlay.isActive(itemID: item.id),
           let bounds = resolveWindowBounds(for: item) {
            overlay.cover(itemID: item.id, cgBounds: bounds)
        }
    }

    // MARK: - Debug

    private func writeDebug(_ text: String) {
        let url = URL(fileURLWithPath: NSHomeDirectory()).appendingPathComponent("Desktop/unhidemenu_debug.txt")
        let existing = (try? String(contentsOf: url, encoding: .utf8)) ?? ""
        try? (existing + text + "\n").write(to: url, atomically: true, encoding: .utf8)
    }

    // MARK: - Private helpers

    private struct StatusWindow {
        let cgWindowID: CGWindowID
        let minX: CGFloat
        let maxX: CGFloat
        let bounds: CGRect
    }

    private func snapshotStatusWindows() -> [StatusWindow] {
        guard let list = CGWindowListCopyWindowInfo([.optionAll], kCGNullWindowID) as? [[String: Any]] else { return [] }
        return list.compactMap { info in
            guard let layer = info[kCGWindowLayer as String] as? Int, layer == 25,
                  let wid = info[kCGWindowNumber as String] as? Int,
                  let b = info[kCGWindowBounds as String] as? [String: CGFloat],
                  let x = b["X"], let w = b["Width"], w > 0,
                  let y = b["Y"], y < 5,
                  let h = b["Height"], h < 50 else { return nil }
            let rect = CGRect(x: x, y: y, width: w, height: h)
            return StatusWindow(cgWindowID: CGWindowID(wid), minX: x, maxX: x + w, bounds: rect)
        }
    }

    private func resolveWindowBounds(for item: MenuBarItem) -> CGRect? {
        snapshotStatusWindows().first(where: {
            item.axPositionX >= $0.minX - 5 && item.axPositionX <= $0.maxX + 5
        })?.bounds
    }

    private func bestName(for element: AXUIElement, app: NSRunningApplication, pid: pid_t) -> String {
        // For third-party apps use the app's own name — it's always right
        if pid != 604 { return app.localizedName ?? app.bundleIdentifier ?? "Unknown" }
        // For Control Centre items, prefer AXDescription ("Battery", "Wi-Fi", etc.)
        var ref: CFTypeRef?
        if AXUIElementCopyAttributeValue(element, kAXDescriptionAttribute as CFString, &ref) == .success,
           let s = ref as? String, !s.isEmpty { return s }
        return app.localizedName ?? "Unknown"
    }

    private func bestIcon(for element: AXUIElement, app: NSRunningApplication, pid: pid_t) -> NSImage? {
        if pid != 604 { return app.icon }
        // Map known Apple menu-extra identifiers to SF symbols
        var idRef: CFTypeRef?
        if AXUIElementCopyAttributeValue(element, kAXIdentifierAttribute as CFString, &idRef) == .success,
           let id = idRef as? String {
            let suffix = id.components(separatedBy: ".").last ?? ""
            let sym: String? = ["battery": "battery.100", "bluetooth": "bluetooth",
                                "wifi": "wifi", "clock": "clock", "volume": "speaker.wave.2",
                                "airplay": "airplayvideo", "focus": "moon",
                                "displays": "display", "accessibility": "accessibility"][suffix]
            if let sym, let img = NSImage(systemSymbolName: sym, accessibilityDescription: nil) { return img }
        }
        return app.icon
    }

    // Re-fetch the AX element for a discovered item (index may shift, so re-match by position)
    private func perAppElement(for item: MenuBarItem) -> AXUIElement? {
        let appEl = AXUIElementCreateApplication(item.processIdentifier)
        var extrasRef: CFTypeRef?
        guard AXUIElementCopyAttributeValue(appEl, "AXExtrasMenuBar" as CFString, &extrasRef) == .success,
              let extras = extrasRef else { return nil }
        var childRef: CFTypeRef?
        guard AXUIElementCopyAttributeValue(extras as! AXUIElement, kAXChildrenAttribute as CFString, &childRef) == .success,
              let cfArr = childRef else { return nil }
        return axElements(from: cfArr as! CFArray).first { el in
            guard let f = readFrame(from: el) else { return false }
            return abs(f.origin.x - item.axPositionX) < 10
        }
    }

    private func axElements(from array: CFArray) -> [AXUIElement] {
        (0..<CFArrayGetCount(array)).compactMap { i in
            guard let ptr = CFArrayGetValueAtIndex(array, i) else { return nil }
            let el: AXUIElement = Unmanaged.fromOpaque(ptr).takeUnretainedValue()
            return CFGetTypeID(el) == AXUIElementGetTypeID() ? el : nil
        }
    }

    private func readFrame(from element: AXUIElement) -> CGRect? {
        var posRef: CFTypeRef?; var sizeRef: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, kAXPositionAttribute as CFString, &posRef) == .success, let pv = posRef,
              AXUIElementCopyAttributeValue(element, kAXSizeAttribute as CFString, &sizeRef) == .success, let sv = sizeRef
        else { return nil }
        var pos = CGPoint.zero; var size = CGSize.zero
        AXValueGetValue(pv as! AXValue, .cgPoint, &pos)
        AXValueGetValue(sv as! AXValue, .cgSize, &size)
        return CGRect(origin: pos, size: size)
    }
}

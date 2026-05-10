import Foundation
import AppKit
import CoreGraphics

struct MenuBarItem: Identifiable {
    var id: UUID
    var bundleIdentifier: String?
    var localizedName: String
    var icon: NSImage?
    var processIdentifier: pid_t
    var axElementIndex: Int
    var axPositionX: CGFloat      // x coord in screen space — used to match CGWindow
    var cgWindowID: CGWindowID?   // layer-25 window that renders this item (owned by controlcenter)
    var originalSize: CGSize
    var isHidden: Bool
}

struct PersistedItem: Codable {
    var id: UUID
    var bundleIdentifier: String?
    var localizedName: String
    var axPositionX: CGFloat
    var isHidden: Bool
}

extension MenuBarItem {
    var persisted: PersistedItem {
        PersistedItem(id: id, bundleIdentifier: bundleIdentifier,
                      localizedName: localizedName, axPositionX: axPositionX, isHidden: isHidden)
    }
}

import SwiftUI

@main
struct UnhideMenuApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate

    var body: some Scene {
        // No visible window — the UI lives in AppDelegate's NSStatusItem + NSPopover.
        Settings { EmptyView() }
    }
}

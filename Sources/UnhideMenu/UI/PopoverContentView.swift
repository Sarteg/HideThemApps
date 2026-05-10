import SwiftUI
import ApplicationServices

struct PopoverContentView: View {
    @Environment(MenuBarItemManager.self) private var manager

    var body: some View {
        mainContent
    }

    private var mainContent: some View {
        VStack(spacing: 0) {
            header
            Divider()
            if !manager.isAccessibilityGranted {
                accessibilityBanner
                Divider()
            }
            collapseToggle
            Divider()
            itemList
            Divider()
            footer
        }
        .frame(width: 300)
    }

    private var accessibilityBanner: some View {
        HStack(spacing: 8) {
            Image(systemName: "lock.shield").foregroundStyle(.orange)
            VStack(alignment: .leading, spacing: 1) {
                Text("Accessibility needed to list apps")
                    .font(.caption).fontWeight(.medium)
                Button("Grant in System Settings") {
                    let opts = ["AXTrustedCheckOptionPrompt": true] as CFDictionary
                    AXIsProcessTrustedWithOptions(opts)
                }
                .font(.caption2)
                .buttonStyle(.plain)
                .foregroundStyle(.blue)
            }
            Spacer()
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(Color.orange.opacity(0.08))
    }

    // MARK: - Header

    private var header: some View {
        HStack {
            Image(systemName: manager.isCollapsed ? "eye.slash" : "eye").foregroundStyle(.secondary)
            Text("HideThemApps").font(.headline)
            Spacer()
            Button { manager.scanAllApps() } label: {
                Image(systemName: "arrow.clockwise")
            }
            .buttonStyle(.plain)
            .help("Rescan apps")
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
    }

    // MARK: - Collapse toggle

    private var collapseToggle: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(manager.isCollapsed ? "Hidden zone: ON" : "Hidden zone: OFF")
                    .font(.subheadline).fontWeight(.medium)
                Text("Cmd+drag icons to the left of the ▌separator")
                    .font(.caption2).foregroundStyle(.secondary)
            }
            Spacer()
            Toggle("", isOn: Binding(
                get: { manager.isCollapsed },
                set: { _ in manager.toggle() }
            ))
            .toggleStyle(.switch)
            .labelsHidden()
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
    }

    // MARK: - Item list

    private var itemList: some View {
        Group {
            if manager.isScanning {
                ProgressView().padding()
            } else if manager.discoveredItems.isEmpty {
                emptyState
            } else {
                List {
                    if !manager.hiddenZoneItems.isEmpty {
                        Section("Hidden zone (left of separator)") {
                            ForEach(manager.hiddenZoneItems, id: \.id) { item in
                                AppItemRow(item: item, inHiddenZone: true)
                            }
                        }
                    }
                    if !manager.visibleZoneItems.isEmpty {
                        Section("Visible (right of separator)") {
                            ForEach(manager.visibleZoneItems, id: \.id) { item in
                                AppItemRow(item: item, inHiddenZone: false)
                            }
                        }
                    }
                }
                .listStyle(.sidebar)
                .frame(minHeight: 80, maxHeight: 360)
            }
        }
    }

    private var emptyState: some View {
        VStack(spacing: 8) {
            Image(systemName: "tray").font(.title2).foregroundStyle(.secondary)
            Text("No menu bar items found").font(.caption).foregroundStyle(.secondary)
            Button("Scan") { manager.scanAllApps() }.buttonStyle(.bordered)
        }
        .padding()
        .frame(maxWidth: .infinity)
    }

    // MARK: - Footer

    private var footer: some View {
        HStack {
            Text("v1.0").font(.caption2).foregroundStyle(.tertiary)
            Spacer()
            Button("Quit") { NSApplication.shared.terminate(nil) }
                .buttonStyle(.plain).font(.caption).foregroundStyle(.secondary)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
    }
}

private struct AppItemRow: View {
    let item: MenuBarItem
    let inHiddenZone: Bool

    var body: some View {
        HStack(spacing: 10) {
            Group {
                if let icon = item.icon {
                    Image(nsImage: icon)
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                } else {
                    Image(systemName: "app.dashed")
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                        .foregroundStyle(.secondary)
                }
            }
            .frame(width: 32, height: 32)
            Text(item.localizedName).lineLimit(1).truncationMode(.tail)
        }
        .padding(.vertical, 3)
    }
}

// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "HideThemApps",
    platforms: [.macOS(.v15)],
    targets: [
        .executableTarget(
            name: "HideThemApps",
            path: "Sources/UnhideMenu",
            linkerSettings: [
                .linkedFramework("AppKit"),
                .linkedFramework("ApplicationServices"),
                .linkedFramework("CoreGraphics"),
            ]
        )
    ]
)

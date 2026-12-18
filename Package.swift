// swift-tools-version:5.3

// WinDock / DeskbarCatalina: builds with Xcode 12.4 (Swift 5.3) on macOS 10.15 Catalina.
// The upstream test suite used swift-testing (Swift 6), which cannot run here, so it was removed.

import PackageDescription

let package = Package(
    name: "DeskBar",
    platforms: [
        .macOS(.v10_15)
    ],
    targets: [
        .target(
            name: "DeskBar",
            path: "Sources/DeskBar"
        )
    ]
)

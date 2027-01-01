// swift-tools-version: 6.0
import Foundation
import PackageDescription

// In-app updates are linked only when SIDECLICK_SPARKLE=1, so a fresh checkout builds and tests without them.
// Explicit rather than auto-detected: a release must fail, not silently ship without its updater.
// See docs/SPARKLE_DEPENDENCY.md.
let sparkleEnabled = Context.environment["SIDECLICK_SPARKLE"] == "1"
let sparklePath = "Dependencies/Sparkle/artifacts/SparkleStatic.xcframework"
if sparkleEnabled, !FileManager.default.fileExists(atPath: Context.packageDirectory + "/" + sparklePath) {
    FileHandle.standardError.write(Data("SIDECLICK_SPARKLE=1 but Sparkle is not prepared. Run Scripts/prepare_sparkle.sh first.\n".utf8))
    exit(1)
}

let package = Package(
    name: "SideClick",
    defaultLocalization: "tr",
    platforms: [
        .macOS(.v13)
    ],
    products: [
        .library(
            name: "SideClickCore",
            targets: ["SideClickCore"]
        ),
        .executable(
            name: "SideClick",
            targets: ["SideClickApp"]
        )
    ],
    dependencies: [
        .package(url: "https://github.com/jaywcjlove/PermissionFlow.git", from: "3.1.0")
    ],
    targets: [
        .target(
            name: "SideClickCore",
            dependencies: [
                .product(name: "SystemSettingsKit", package: "PermissionFlow")
            ],
            path: "Sources/SideClickCore"
        ),
        .executableTarget(
            name: "SideClickApp",
            dependencies: [
                "SideClickCore",
                .product(name: "PermissionFlow", package: "PermissionFlow"),
                .product(name: "PermissionFlowInputMonitoringStatus", package: "PermissionFlow"),
                .product(name: "SystemSettingsKit", package: "PermissionFlow")
            ] + (sparkleEnabled ? ["Sparkle"] : []),
            path: "Sources/SideClickApp",
            swiftSettings: sparkleEnabled ? [.define("SIDECLICK_SPARKLE")] : []
        ),
        .executableTarget(
            name: "SideClickVerify",
            dependencies: ["SideClickCore"],
            path: "Tests/SideClickVerify"
        ),
        .testTarget(
            name: "SideClickCoreTests",
            dependencies: ["SideClickCore"],
            path: "Tests/SideClickCoreTests"
        )
    ] + (sparkleEnabled ? [.binaryTarget(name: "Sparkle", path: sparklePath)] : [])
)

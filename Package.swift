// swift-tools-version: 6.0
import PackageDescription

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
                .product(name: "PermissionFlowStatusStore", package: "PermissionFlow"),
                .product(name: "SystemSettingsKit", package: "PermissionFlow")
            ],
            path: "Sources/SideClickApp"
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
    ]
)

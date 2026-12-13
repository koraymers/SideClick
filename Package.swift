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
    targets: [
        .target(
            name: "SideClickCore",
            path: "Sources/SideClickCore"
        ),
        .executableTarget(
            name: "SideClickApp",
            dependencies: ["SideClickCore"],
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

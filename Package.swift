// swift-tools-version: 6.0

import PackageDescription

let package = Package(
    name: "OpenFolderIcons",
    platforms: [
        .macOS(.v13)
    ],
    products: [
        .library(name: "FolderIconCore", targets: ["FolderIconCore"]),
        .executable(name: "OpenFolderIcons", targets: ["FolderIconApp"])
    ],
    targets: [
        .target(
            name: "FolderIconCore",
            resources: [
                .process("Resources")
            ]
        ),
        .executableTarget(
            name: "FolderIconApp",
            dependencies: ["FolderIconCore"]
        ),
        .testTarget(
            name: "FolderIconCoreTests",
            dependencies: ["FolderIconCore"]
        )
    ]
)

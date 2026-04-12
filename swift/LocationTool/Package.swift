// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "LocationTool",
    platforms: [
        .macOS(.v13)
    ],
    dependencies: [],
    targets: [
        .executableTarget(
            name: "LocationTool",
            dependencies: [],
            resources: [
                .process("Info.plist")
            ]
        )
    ]
)
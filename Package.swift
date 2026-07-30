// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "TimeZoneWidget",
    platforms: [.macOS(.v14)],
    targets: [
        .executableTarget(
            name: "TimeZoneWidget",
            path: "Sources/TimeZoneWidget"
        ),
        .testTarget(
            name: "TimeZoneWidgetTests",
            dependencies: ["TimeZoneWidget"],
            path: "Tests/TimeZoneWidgetTests"
        ),
    ]
)

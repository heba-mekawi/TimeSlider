// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "TimeSlider",
    platforms: [.macOS(.v14)],
    targets: [
        .executableTarget(
            name: "TimeSlider",
            path: "Sources/TimeSlider"
        ),
        .testTarget(
            name: "TimeSliderTests",
            dependencies: ["TimeSlider"],
            path: "Tests/TimeSliderTests"
        ),
    ]
)

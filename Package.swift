// swift-tools-version:5.7
import PackageDescription

let package = Package(
    name: "ProjectArchiver",
    platforms: [
        .macOS(.v13)
    ],
    targets: [
        .executableTarget(
            name: "ProjectArchiver",
            path: "Sources/ProjectArchiver"
        ),
        .testTarget(
            name: "ProjectArchiverTests",
            dependencies: ["ProjectArchiver"],
            path: "Tests/ProjectArchiverTests"
        )
    ]
)

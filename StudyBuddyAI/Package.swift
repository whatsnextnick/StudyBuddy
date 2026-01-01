// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "StudyBuddyAI",
    platforms: [
        .iOS(.v17)
    ],
    products: [
        .library(
            name: "StudyBuddyAI",
            targets: ["StudyBuddyAI"]
        )
    ],
    targets: [
        .target(
            name: "StudyBuddyAI",
            dependencies: [],
            path: "StudyBuddyAI"
        )
    ]
)

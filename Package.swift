// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "TwoAMCam",
    platforms: [
        .iOS(.v16)
    ],
    products: [
        .library(
            name: "TwoAMCam",
            targets: ["TwoAMCam"]
        )
    ],
    targets: [
        .target(
            name: "TwoAMCam",
            path: "TwoAMCam",
            exclude: ["Info.plist"]
        )
    ]
)

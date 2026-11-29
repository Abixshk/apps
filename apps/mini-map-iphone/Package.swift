// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "MiniMapBridge",
    platforms: [
        .iOS(.v16) 
        .macOS(.v10_15)
    ],
    products: [
        .library(
            name: "MiniMapBridge",
            targets: ["MiniMapBridge"]
        )
    ],
    targets: [
        .target(
            name: "MiniMapBridge",
            path: "Sources"
        )
    ]
)
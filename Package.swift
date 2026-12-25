// swift-tools-version: 6.0
import PackageDescription

let package = Package(
  name: "TenderWhile",
  platforms: [.macOS(.v14), .iOS(.v17)],
  targets: [
    .target(name: "Room", path: "Room"),
    .target(name: "ShareCore", path: "ShareCore"),
    .target(name: "Storage", dependencies: ["Room", "ShareCore"], path: "App/Storage"),
    .testTarget(name: "RoomTests", dependencies: ["Room", "Storage", "ShareCore"], path: "Tests"),
  ])

// swift-tools-version: 6.0
import PackageDescription

let package = Package(
  name: "TenderWhile",
  targets: [
    .target(name: "Room", path: "Room"),
    .target(name: "Storage", dependencies: ["Room"], path: "App/Storage"),
    .testTarget(name: "RoomTests", dependencies: ["Room", "Storage"], path: "Tests"),
  ])

// swift-tools-version: 6.0
import PackageDescription

let package = Package(
  name: "TenderWhile",
  targets: [
    .target(name: "Room", path: "Room"),
    .testTarget(name: "RoomTests", dependencies: ["Room"], path: "Tests"),
  ])

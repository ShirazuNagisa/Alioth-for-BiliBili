// swift-tools-version: 5.10
import PackageDescription

let package = Package(
  name: "AliothWire", platforms: [.iOS("26.0"), .macOS(.v13)],
  products: [.library(name: "AliothWire", targets: ["AliothWire"])],
  dependencies: [
    .package(
      url: "https://github.com/apple/swift-protobuf.git",
      revision: "c6fe6442e6a64250495669325044052e113e990c")
  ],
  targets: [
    .systemLibrary(name: "AliothWireZlib"),
    .systemLibrary(name: "CBrotli"),
    .target(
      name: "AliothWire",
      dependencies: [
        "AliothWireZlib", .target(name: "CBrotli", condition: .when(platforms: [.linux])),
        .product(name: "SwiftProtobuf", package: "swift-protobuf"),
      ]),
    .testTarget(name: "AliothWireTests", dependencies: ["AliothWire"]),
  ]
)

// swift-tools-version: 5.10
import PackageDescription

let package = Package(
  name: "AliothArchive", platforms: [.iOS("26.0"), .macOS(.v13)],
  products: [.library(name: "AliothArchive", targets: ["AliothArchive"])],
  dependencies: [
    .package(
      url: "https://github.com/weichsel/ZIPFoundation.git",
      revision: "22787ffb59de99e5dc1fbfe80b19c97a904ad48d")
  ],
  targets: [
    .target(
      name: "AliothArchive", dependencies: [.product(name: "ZIPFoundation", package: "ZIPFoundation")]
    ),
    .testTarget(
      name: "AliothArchiveTests", dependencies: ["AliothArchive"], resources: [.process("Fixtures")]),
  ]
)

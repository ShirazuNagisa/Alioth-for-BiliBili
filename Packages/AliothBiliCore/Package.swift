// swift-tools-version: 5.10
import PackageDescription

// AliothBiliCore v1 — the complete Bilibili backend + media kernel extracted
// from LiLite. Sources live under Sources/AliothBiliCore/{Core,Media} and are
// staged by Tools/stage.py + Tools/stage_media.py from the upstream reference
// (never hand-edit staged copies; edit manifests/overrides, then restage).
// The app target compiles these sources into the app module as well (see
// workspace ARCHITECTURE.md "module strategy"); this package target exists so
// the kernel also builds and can be tested standalone.
let package = Package(
  name: "AliothBiliCore",
  platforms: [.iOS("26.0"), .macOS(.v13)],
  products: [.library(name: "AliothBiliCore", targets: ["AliothBiliCore"])],
  dependencies: [
    .package(path: "../AliothWire"),
    .package(path: "../AliothArchive"),
    .package(path: "../ColorKit"),
    .package(path: "../MediaKit"),
  ],
  targets: [
    .target(
      name: "AliothBiliCore",
      dependencies: [
        .product(name: "AliothWire", package: "AliothWire"),
        .product(name: "AliothArchive", package: "AliothArchive"),
        .product(name: "MaterialColorUtilities", package: "ColorKit"),
        .product(name: "CLiveRemux", package: "MediaKit"),
        .product(name: "CMPV", package: "MediaKit"),
      ]
    )
  ]
)

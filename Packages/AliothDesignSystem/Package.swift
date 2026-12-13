// swift-tools-version: 6.0
import PackageDescription

// AliothDesignSystem — 前端设计系统与跨模块契约。
//
// 约束（见 docs/frontend/technical-plan.md §2-3）：
// 1. 本包**不依赖内核**，只放展示模型、服务协议、路由类型与通用组件；
//    内核适配层（App target 内）实现这些协议，视图只依赖协议 + 展示模型。
// 2. 新代码用 Swift 6 语言模式，作为并发规范样板。
// 3. 平台只声明 iOS：内核 MediaKit 只有 iOS 切片，Mac 本期不可行；
//    后续要复用时再抽 UIImage 之类的平台类型。
let package = Package(
  name: "AliothDesignSystem",
  platforms: [.iOS("26.0")],
  products: [
    .library(name: "AliothDesignSystem", targets: ["AliothDesignSystem"])
  ],
  targets: [
    .target(
      name: "AliothDesignSystem",
      swiftSettings: [.swiftLanguageMode(.v6)]
    )
  ]
)

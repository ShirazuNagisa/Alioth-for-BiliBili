import SwiftUI

/// `ArtworkLoader` 的环境注入点。
///
/// 视图只认这个协议，不认内核 `ArtworkStore`；App 适配层在根视图上
/// `.environment(\.artworkLoader, adapter)` 一次注入即可。
///
/// 键与 `EnvironmentValues` 扩展都放在包内，外部不直接接触 `EnvironmentKey`。
private struct ArtworkLoaderKey: EnvironmentKey {
  // 计算属性而不是 `static let`：`any ArtworkLoader` 是 MainActor 隔离的协议存在类型，
  // 存成全局常量在 Swift 6 下不安全。
  static var defaultValue: (any ArtworkLoader)? { nil }
}

public extension EnvironmentValues {
  /// 当前图片加载器。nil 时 `ArtworkImage` / `AvatarView` 显示中性占位，不崩溃。
  var artworkLoader: (any ArtworkLoader)? {
    get { self[ArtworkLoaderKey.self] }
    set { self[ArtworkLoaderKey.self] = newValue }
  }
}

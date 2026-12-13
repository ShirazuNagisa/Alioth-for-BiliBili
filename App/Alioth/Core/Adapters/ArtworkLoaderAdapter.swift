import AliothDesignSystem
import UIKit

/// 契约 `ArtworkLoader` 的内核适配：全部走内核 `ArtworkStore`，
/// 不在 App 层另建图片管线（缓存、代理、降采样规则都在内核）。
@MainActor
final class ArtworkLoaderAdapter: ArtworkLoader {
  /// 契约签名收非可选 URL；内核的静态方法收可选 URL 并自带默认 `maximum`。
  func cachedImage(_ url: URL, pixels: Int) -> UIImage? {
    ArtworkStore.cachedImage(url, pixels: pixels)
  }

  /// 内核的异步入口在 actor 上，带默认 `maximum`；契约只暴露 `pixels`。
  func image(_ url: URL, pixels: Int) async throws -> UIImage {
    try await ArtworkStore.shared.image(url, pixels: pixels)
  }
}

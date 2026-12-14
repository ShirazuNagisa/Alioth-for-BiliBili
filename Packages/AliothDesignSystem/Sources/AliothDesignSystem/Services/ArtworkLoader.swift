import UIKit

/// 图片加载器。
///
/// 实现方包内核 `ArtworkStore`（URLSession + 内存/磁盘缓存 + ImageIO 降采样），
/// **不要**在适配层另建图片管线。
///
/// `pixels` 是目标最大边像素数；实现方负责按内核 `ArtworkCacheRules` 的桶
/// （96/192/384/768/1536/2048）取整与 clamp，调用方只需按实际显示尺寸估算。
@MainActor
public protocol ArtworkLoader: AnyObject {
  /// 同步命中缓存时直接返回，用于首帧零等待；未命中返回 nil。
  func cachedImage(_ url: URL, pixels: Int) -> UIImage?
  /// 异步取图（命中缓存时立即返回）。
  func image(_ url: URL, pixels: Int) async throws -> UIImage
}

/// 按显示尺寸估算目标像素数：`max(宽, 高) × min(8, scale)`。
public enum ArtworkSizing {
  public static func pixels(for size: CGSize, scale: CGFloat) -> Int {
    let edge = max(size.width, size.height)
    guard edge > 0 else { return 96 }
    let required = edge * min(8, max(1, scale))
    // 内核缓存键按固定桶复用；请求精确像素会让同一封面在不同页面重复解码。
    // 取最接近显示需求的桶，避免向上取整把 491px 的卡片解码成 768px（内存会明显上涨）。
    let buckets = [96, 192, 384, 768, 1536, 2048]
    return buckets.min(by: { abs(CGFloat($0) - required) < abs(CGFloat($1) - required) }) ?? 2048
  }
}

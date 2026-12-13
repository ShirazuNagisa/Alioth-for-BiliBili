import SwiftUI
import UIKit

/// 预览用图片加载器：**不联网**。
///
/// 同步缓存永远返回 nil（走异步路径），异步按 url 的哈希生成一张
/// 16:9 渐变图，让预览能真实反映「占位 → 出图」的过渡。
@MainActor
public final class PreviewArtworkLoader: ArtworkLoader {
  /// 模拟网络延迟；`.zero` 表示立即返回。
  public var delay: Duration

  public init(delay: Duration = .milliseconds(250)) {
    self.delay = delay
  }

  public func cachedImage(_ url: URL, pixels: Int) -> UIImage? { nil }

  public func image(_ url: URL, pixels: Int) async throws -> UIImage {
    if delay > .zero {
      try await Task.sleep(for: delay)
    }
    return Self.placeholder(for: url, pixels: pixels)
  }

  private static func placeholder(for url: URL, pixels: Int) -> UIImage {
    let edge = min(CGFloat(max(96, pixels)), Sizing.previewArtworkMaxEdge)
    let size = CGSize(width: edge, height: edge / Sizing.coverAspectRatio)
    let renderer = UIGraphicsImageRenderer(size: size)
    return renderer.image { context in
      let seed = Double(abs(url.absoluteString.hashValue % 360)) / 360
      let start = UIColor(hue: seed, saturation: 0.45, brightness: 0.85, alpha: 1)
      let end = UIColor(hue: (seed + 0.12).truncatingRemainder(dividingBy: 1),
                        saturation: 0.6,
                        brightness: 0.6,
                        alpha: 1)
      let colors = [start.cgColor, end.cgColor] as CFArray
      guard let space = CGColorSpace(name: CGColorSpace.sRGB),
            let gradient = CGGradient(colorsSpace: space, colors: colors, locations: [0, 1])
      else {
        context.cgContext.setFillColor(start.cgColor)
        context.cgContext.fill(CGRect(origin: .zero, size: size))
        return
      }
      context.cgContext.drawLinearGradient(
        gradient,
        start: .zero,
        end: CGPoint(x: size.width, y: size.height),
        options: []
      )
    }
  }
}

public extension View {
  /// 给 `#Preview` 装上不联网的图片加载器。
  func previewArtworkLoader(_ loader: PreviewArtworkLoader = PreviewArtworkLoader()) -> some View {
    environment(\.artworkLoader, loader)
  }
}

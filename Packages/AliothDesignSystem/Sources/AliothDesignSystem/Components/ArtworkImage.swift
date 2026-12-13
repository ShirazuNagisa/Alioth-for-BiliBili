import SwiftUI
import UIKit

/// 异步封面 / 配图视图。
///
/// 行为：
/// 1. 同步查缓存（`loader.cachedImage(url:pixels:)`），命中则首帧零等待直接画；
/// 2. 未命中再 `await loader.image(url,pixels:)`，用 `.task(id:)` 绑定
///    「url + 目标像素」，尺寸或 url 变化自动重取，离开视图自动取消；
/// 3. `pixels` 由 `GeometryReader` 量到的**实际显示尺寸** × `displayScale` 得出，
///    不依赖 `UIScreen`，也不写死尺寸；
/// 4. loader 为 nil / url 为 nil / 加载失败时显示中性占位（语义色 + SF Symbol），不空白。
///
/// 调用方负责给出确定尺寸（例如 `.aspectRatio(16.0 / 9.0, contentMode: .fit)`），
/// 本视图内部按 `.fill` 铺满并自行裁切。
public struct ArtworkImage: View {
  private let url: URL?
  private let contentMode: ContentMode
  private let placeholderSystemImage: String
  private let accessibilityLabel: String?

  @Environment(\.artworkLoader) private var loader
  @Environment(\.displayScale) private var displayScale
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @State private var loaded: Loaded?

  /// 已落地的图片；带着 url 与像素一起存，尺寸变化时不会拿旧图顶一下。
  private struct Loaded: Equatable {
    let url: URL
    let pixels: Int
    let image: UIImage
  }

  private struct Request: Equatable {
    let url: URL?
    let pixels: Int
  }

  public init(
    url: URL?,
    contentMode: ContentMode = .fill,
    placeholderSystemImage: String = "photo",
    accessibilityLabel: String? = nil
  ) {
    self.url = url
    self.contentMode = contentMode
    self.placeholderSystemImage = placeholderSystemImage
    self.accessibilityLabel = accessibilityLabel
  }

  public var body: some View {
    GeometryReader { proxy in
      let pixels = ArtworkSizing.pixels(for: proxy.size, scale: displayScale)
      ZStack {
        if let url, let loader, let hit = loader.cachedImage(url, pixels: pixels) {
          image(hit)
        } else if let loaded, loaded.url == url, loaded.pixels == pixels {
          image(loaded.image)
        } else {
          placeholder
        }
      }
      .frame(maxWidth: .infinity, maxHeight: .infinity)
      .task(id: Request(url: url, pixels: pixels)) {
        await load(url: url, pixels: pixels)
      }
    }
    .clipped()
    .animation(reduceMotion ? nil : Motion.standard, value: loaded?.pixels)
    .modifier(ArtworkAccessibility(label: accessibilityLabel))
  }

  private func image(_ uiImage: UIImage) -> some View {
    Image(uiImage: uiImage)
      .resizable()
      .aspectRatio(contentMode: contentMode)
  }

  private var placeholder: some View {
    Color.secondary.opacity(0.12)
      .overlay {
        Image(systemName: placeholderSystemImage)
          .font(.footnote)
          .imageScale(.large)
          .foregroundStyle(Color.secondary)
      }
  }

  private func load(url: URL?, pixels: Int) async {
    guard let url, let loader else { return }
    // 缓存已命中时 body 已经直接画了，不需要再走一次异步。
    guard loader.cachedImage(url, pixels: pixels) == nil else { return }
    do {
      let image = try await loader.image(url, pixels: pixels)
      guard !Task.isCancelled else { return }
      loaded = Loaded(url: url, pixels: pixels, image: image)
    } catch {
      guard !Task.isCancelled else { return }
      // 失败就停在占位上，不清空已有图片，避免网络抖动时闪烁。
    }
  }
}

/// 传了标签就当图片元素播报，没传就当装饰隐藏（卡片自己会组合标签）。
private struct ArtworkAccessibility: ViewModifier {
  let label: String?

  func body(content: Content) -> some View {
    if let label {
      content
        .accessibilityElement()
        .accessibilityLabel(Text(verbatim: label))
    } else {
      content.accessibilityHidden(true)
    }
  }
}

#Preview("ArtworkImage") {
  VStack(spacing: Spacing.l) {
    ArtworkImage(url: PreviewFixtures.artworkURLs.first)
      .aspectRatio(Sizing.coverAspectRatio, contentMode: .fit)
      .clipShape(ConcentricRectangle(corners: .concentric(minimum: .fixed(CornerRadius.card))))
    ArtworkImage(url: nil)
      .frame(height: 120)
      .clipShape(ConcentricRectangle(corners: .concentric(minimum: .fixed(CornerRadius.card))))
  }
  .padding(Spacing.l)
  .previewArtworkLoader()
}

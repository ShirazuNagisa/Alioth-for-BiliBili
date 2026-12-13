import SwiftUI

/// 圆形头像。
///
/// 复用 `ArtworkImage`（同一套 loader 注入与缓存优先策略），
/// 无 url / 加载失败 / 没有 loader 时用 SF Symbol 兜底。
public struct AvatarView: View {
  /// 直径档位；实际尺寸跟随 Dynamic Type 缩放。
  public enum Size: Sendable, Hashable {
    case small
    case medium
    /// 根页面标题栏的头像（Apple Music 式，约 36pt）。
    case header
    case large
  }

  private let url: URL?
  private let size: Size
  private let accessibilityLabel: String?

  @ScaledMetric(relativeTo: .footnote) private var smallDiameter: CGFloat = Sizing.avatarSmall
  @ScaledMetric(relativeTo: .footnote) private var mediumDiameter: CGFloat = Sizing.avatarMedium
  @ScaledMetric(relativeTo: .headline) private var headerDiameter: CGFloat = Sizing.avatarHeader
  @ScaledMetric(relativeTo: .footnote) private var largeDiameter: CGFloat = Sizing.avatarLarge

  public init(url: URL?, size: Size = .medium, accessibilityLabel: String? = nil) {
    self.url = url
    self.size = size
    self.accessibilityLabel = accessibilityLabel
  }

  private var diameter: CGFloat {
    switch size {
    case .small: smallDiameter
    case .medium: mediumDiameter
    case .header: headerDiameter
    case .large: largeDiameter
    }
  }

  public var body: some View {
    ArtworkImage(
      url: url,
      placeholderSystemImage: "person.crop.circle.fill",
      accessibilityLabel: accessibilityLabel
    )
    .frame(width: diameter, height: diameter)
    .clipShape(Circle())
  }
}

#Preview("AvatarView") {
  HStack(spacing: Spacing.l) {
    AvatarView(url: PreviewFixtures.artworkURLs.first, size: .small)
    AvatarView(url: PreviewFixtures.artworkURLs.first, size: .medium)
    AvatarView(url: PreviewFixtures.artworkURLs.first, size: .large)
    AvatarView(url: nil, size: .large)
  }
  .padding(Spacing.l)
  .previewArtworkLoader()
}

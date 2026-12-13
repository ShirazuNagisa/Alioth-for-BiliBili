import SwiftUI

/// 首屏骨架占位。
///
/// 用 `.redacted(reason: .placeholder)` 的静态骨架，**不用转圈**；
/// 版式与 `VideoCard` 一一对应，替换时不会跳版。
/// 占位文字只是给 redacted 提供行宽，永远不会真的显示出来。
public struct VideoCardSkeleton: View {
  private let showsAvatar: Bool

  @ScaledMetric(relativeTo: .footnote) private var avatarDiameter: CGFloat = Sizing.avatarMedium

  public init(showsAvatar: Bool = true) {
    self.showsAvatar = showsAvatar
  }

  public var body: some View {
    VStack(alignment: .leading, spacing: Spacing.s) {
      Color.secondary.opacity(0.12)
        .aspectRatio(Sizing.coverAspectRatio, contentMode: .fit)
        .clipShape(CoverShape.rounded)

      HStack(alignment: .top, spacing: Spacing.s) {
        if showsAvatar {
          Circle()
            .fill(Color.secondary.opacity(0.12))
            .frame(width: avatarDiameter, height: avatarDiameter)
        }
        VStack(alignment: .leading, spacing: Spacing.xxs) {
          Text(verbatim: "Placeholder placeholder")
            .font(.subheadline)
            .lineLimit(2)
          Text(verbatim: "Placeholder")
            .font(.caption)
        }
      }
    }
    .redacted(reason: .placeholder)
    .accessibilityHidden(true)
  }
}

#Preview("VideoCardSkeleton") {
  ScrollView {
    LazyVGrid(
      columns: [GridItem(.adaptive(minimum: Sizing.cardMinWidth), spacing: Spacing.l)],
      spacing: Spacing.l
    ) {
      ForEach(0..<6, id: \.self) { _ in
        VideoCardSkeleton()
      }
    }
    .padding(Spacing.l)
  }
}

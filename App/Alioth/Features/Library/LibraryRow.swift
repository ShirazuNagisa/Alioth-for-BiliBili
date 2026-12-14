import AliothDesignSystem
import SwiftUI

/// 媒体库列表行：16:9 小封面 + 标题 + 副行 + 右箭头（由外面的 `NavigationLink` 提供）。
///
/// 不可用条目（失效收藏、音频、课程等）整体降透明度并显示状态标签，
/// 不占用箭头位置，也不会被误点。
struct LibraryRow: View {
  let item: LibraryRowModel
  @Environment(\.dynamicTypeSize) private var dynamicTypeSize

  private var thumbnailWidth: CGFloat { dynamicTypeSize.isAccessibilitySize ? 160 : 96 }
  private var thumbnailHeight: CGFloat { thumbnailWidth / Sizing.coverAspectRatio }

  var body: some View {
    Group {
      if dynamicTypeSize.isAccessibilitySize {
        VStack(alignment: .leading, spacing: Spacing.s) {
          thumbnail
          info
          if let badge = displayBadge { Badge(badge) }
        }
      } else {
        HStack(spacing: Spacing.m) {
          thumbnail
          info
          Spacer(minLength: Spacing.s)
          if let badge = displayBadge { Badge(badge) }
        }
      }
    }
    .padding(.vertical, Spacing.xs)
    .opacity(item.isUnavailable ? 0.5 : 1)
    .accessibilityElement(children: .combine)
  }

  private var info: some View {
    VStack(alignment: .leading, spacing: Spacing.xxs) {
      Text(item.title)
        .font(.body)
        .lineLimit(dynamicTypeSize.isAccessibilitySize ? 3 : 2)
      if let subtitle {
        Text(subtitle)
          .font(.footnote)
          .foregroundStyle(Color.secondary)
          .lineLimit(dynamicTypeSize.isAccessibilitySize ? 2 : 1)
      }
    }
  }

  @ViewBuilder private var thumbnail: some View {
    if isCreator {
      AvatarView(url: item.coverURL, size: .large, accessibilityLabel: item.title)
        .frame(width: thumbnailWidth, height: thumbnailHeight)
    } else {
      ArtworkImage(
        url: item.coverURL,
        placeholderSystemImage: "play.rectangle",
        accessibilityLabel: item.title
      )
      .frame(width: thumbnailWidth, height: thumbnailHeight)
      .clipShape(
        ConcentricRectangle(corners: .concentric(minimum: .fixed(CornerRadius.badge)))
      )
    }
  }

  /// 关注列表用圆形头像，其余用 16:9 封面。
  private var isCreator: Bool {
    if case .creator = item.target { return true }
    return false
  }

  /// 状态标签：优先用适配层给的文案；不可用但没标签时兜底显示「不可用」。
  private var displayBadge: String? {
    if let badge = item.badge { return badge }
    return item.isUnavailable ? String(localized: "不可用") : nil
  }

  /// 副行：内核文案 + 本地化进度；两者都有时用「·」分隔。
  private var subtitle: String? {
    var parts: [String] = []
    if let value = item.subtitle, !value.isEmpty {
      parts.append(value)
    }
    if let progressText {
      parts.append(progressText)
    }
    return parts.isEmpty ? nil : parts.joined(separator: " · ")
  }

  private var progressText: String? {
    guard let progress = item.progress else { return nil }
    if progress >= 0.999 { return String(localized: "已看完") }
    guard progress > 0 else { return nil }
    return String(localized: "已看 \(Int((progress * 100).rounded()))%")
  }
}

#Preview("行样式") {
  List {
    ForEach(LibraryRowModel.previewRows) { item in
      LibraryRow(item: item)
    }
  }
  .listStyle(.plain)
  .previewArtworkLoader()
}

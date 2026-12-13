import AliothDesignSystem
import SwiftUI

/// 标题区：多行标题、播放数据、UP 主行（头像 + 昵称 + 粉丝数 + 关注按钮）。
///
/// 标题刻意不放 `navigationTitle`：zoom 转场从封面长出来时，
/// 导航栏里再出现一份标题会重复；返回交给系统。
struct VideoDetailHeader: View {
  let detail: VideoDetailModel
  let isFollowed: Bool
  let followerCount: Int?
  let onToggleFollow: () -> Void

  var body: some View {
    VStack(alignment: .leading, spacing: Spacing.m) {
      Text(verbatim: detail.title)
        .font(.title3.weight(.semibold))
        .foregroundStyle(Color.primary)
        .fixedSize(horizontal: false, vertical: true)
        .textSelection(.enabled)
        .accessibilityAddTraits(.isHeader)

      if !metaText.isEmpty {
        Text(verbatim: metaText)
          .font(.footnote)
          .foregroundStyle(Color.secondary)
          .fixedSize(horizontal: false, vertical: true)
      }

      if let author = detail.author {
        authorRow(author)
      }
    }
  }

  // MARK: - UP 主行

  private func authorRow(_ author: CreatorSummary) -> some View {
    HStack(alignment: .center, spacing: Spacing.m) {
      AvatarView(url: author.avatarURL, size: .large, accessibilityLabel: author.name)

      VStack(alignment: .leading, spacing: Spacing.xxs) {
        Text(verbatim: author.name)
          .font(.subheadline.weight(.medium))
          .lineLimit(2)
        if let followers = CountFormatter.string(from: followerCount) {
          Text("\(followers) 粉丝")
            .font(.caption)
            .foregroundStyle(Color.secondary)
        }
      }

      Spacer(minLength: Spacing.s)

      if author.mid > 0 {
        followButton
      }
    }
  }

  @ViewBuilder private var followButton: some View {
    if isFollowed {
      Button(action: onToggleFollow) {
        Text("已关注")
          .font(.subheadline.weight(.medium))
          .frame(minWidth: 64, minHeight: Sizing.minTapTarget)
          .contentShape(Rectangle())
      }
      .buttonStyle(.bordered)
      .accessibilityLabel(Text("已关注"))
      .accessibilityAddTraits(.isSelected)
    } else {
      Button(action: onToggleFollow) {
        Text("关注")
          .font(.subheadline.weight(.medium))
          .frame(minWidth: 64, minHeight: Sizing.minTapTarget)
          .contentShape(Rectangle())
      }
      .buttonStyle(.borderedProminent)
      .accessibilityLabel(Text("关注"))
    }
  }

  // MARK: - 播放数据

  /// 「12.3万 播放 · 234 弹幕 · 3 天前」。
  ///
  /// 缺字段就整段省略，不用 0 占位（来源没给不等于 0）。
  private var metaText: String {
    var parts: [String] = []
    if let views = CountFormatter.string(from: detail.views) {
      parts.append(String(localized: "\(views) 播放"))
    }
    if let danmaku = CountFormatter.string(from: detail.danmakuCount) {
      parts.append(String(localized: "\(danmaku) 弹幕"))
    }
    if let published = RelativeDateFormatter.string(from: detail.publishedAt) {
      parts.append(published)
    }
    return parts.joined(separator: " · ")
  }
}

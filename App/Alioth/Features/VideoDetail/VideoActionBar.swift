import AliothDesignSystem
import SwiftUI

/// 互动操作栏：点赞 / 投币 / 收藏 / 分享，等宽四项。
///
/// 只负责呈现与转发回调；登录引导、网络请求都在页面 / 状态机那一层，
/// 所以 `#Preview` 可以用空回调查看各种选中态。
struct VideoActionBar: View {
  let detail: VideoDetailModel
  let engagement: EngagementState
  let onLike: () -> Void
  let onCoins: (Int) -> Void
  let onFavorite: () -> Void

  @Environment(\.dynamicTypeSize) private var dynamicTypeSize

  var body: some View {
    Group {
      if dynamicTypeSize.isAccessibilitySize {
        LazyVGrid(
          columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: Spacing.m
        ) {
          items
        }
      } else {
        HStack(alignment: .top, spacing: Spacing.s) {
          items
        }
      }
    }
  }

  @ViewBuilder private var items: some View {
    likeButton
    coinButton
    favoriteButton
    shareButton
  }

  // MARK: - 点赞

  private var likeButton: some View {
    Button(action: onLike) {
      item(
        systemImage: engagement.isLiked ? "hand.thumbsup.fill" : "hand.thumbsup",
        title: String(localized: "点赞"),
        count: CountFormatter.string(from: detail.likeCount),
        isActive: engagement.isLiked
      )
    }
    .buttonStyle(.plain)
    .accessibilityLabel(Text("点赞"))
    .accessibilityValue(
      Text(
        selectionValue(
          engagement.isLiked, on: "已选中", off: "未选中",
          count: CountFormatter.string(from: detail.likeCount))))
  }

  // MARK: - 投币

  /// 还能投几枚（转载 1 枚、自制 2 枚）。
  private var remainingCoins: Int {
    max(0, detail.maxCoins - (engagement.coinedCount ?? (engagement.isCoined ? 1 : 0)))
  }

  @ViewBuilder private var coinButton: some View {
    if remainingCoins > 0 {
      Menu {
        Button("投 1 枚币") { onCoins(1) }
        if detail.maxCoins > 1, remainingCoins > 1 {
          Button("投 2 枚币") { onCoins(2) }
        }
      } label: {
        item(
          systemImage: "yensign.circle",
          title: String(localized: "投币"),
          count: CountFormatter.string(from: detail.coinCount),
          isActive: engagement.isCoined
        )
      }
      .accessibilityLabel(Text("投币"))
      .accessibilityValue(
        Text(
          selectionValue(
            engagement.isCoined, on: "已投币", off: "未投币",
            count: CountFormatter.string(from: detail.coinCount))))
    } else {
      // 已投满：显示填充态并禁用（保留填充图标，避免被系统 disabled 淡化）。
      item(
        systemImage: "yensign.circle.fill",
        title: String(localized: "投币"),
        count: CountFormatter.string(from: detail.coinCount),
        isActive: true
      )
      .accessibilityElement(children: .ignore)
      .accessibilityLabel(Text("投币"))
      .accessibilityValue(
        Text(
          selectionValue(
            true, on: "已投满", off: "未投满",
            count: CountFormatter.string(from: detail.coinCount))))
    }
  }

  // MARK: - 收藏

  private var favoriteButton: some View {
    Button(action: onFavorite) {
      item(
        systemImage: engagement.isFavorited ? "star.fill" : "star",
        title: String(localized: "收藏"),
        count: CountFormatter.string(from: detail.favoriteCount),
        isActive: engagement.isFavorited
      )
    }
    .buttonStyle(.plain)
    .accessibilityLabel(Text("收藏"))
    .accessibilityValue(
      Text(
        selectionValue(
          engagement.isFavorited, on: "已收藏", off: "未收藏",
          count: CountFormatter.string(from: detail.favoriteCount))))
  }

  // MARK: - 分享

  private var shareButton: some View {
    ShareLink(item: shareURL) {
      item(
        systemImage: "square.and.arrow.up",
        title: String(localized: "分享"),
        count: CountFormatter.string(from: detail.shareCount),
        isActive: false
      )
    }
    .buttonStyle(.plain)
    .accessibilityLabel(Text("分享"))
    .accessibilityValue(Text(CountFormatter.string(from: detail.shareCount) ?? ""))
  }

  // MARK: - 组件

  /// 等宽单项：图标 + 名称 +（可选）计数。计数缺失时整行省略，不写 0。
  private func item(
    systemImage: String, title: String, count: String?, isActive: Bool
  ) -> some View {
    VStack(spacing: Spacing.xxs) {
      Image(systemName: systemImage)
        .font(.title3)
        .frame(height: 24)
      Text(verbatim: title)
        .font(.caption)
        .lineLimit(1)
        .minimumScaleFactor(0.8)
      if let count {
        Text(verbatim: count)
          .font(.caption2)
          .monospacedDigit()
          .lineLimit(1)
          .minimumScaleFactor(0.8)
      }
    }
    .foregroundStyle(isActive ? Color.accentColor : Color.primary)
    .frame(maxWidth: .infinity, minHeight: Sizing.minTapTarget, alignment: .top)
    .contentShape(Rectangle())
  }

  private func selectionValue(
    _ isActive: Bool, on: String.LocalizationValue, off: String.LocalizationValue,
    count: String? = nil
  ) -> String {
    let state = isActive ? String(localized: on) : String(localized: off)
    guard let count, !count.isEmpty else { return state }
    return "\(state)，\(count)"
  }

  /// 分享链接。bvid 从详情来，正常情况下一定合法；兜底站点首页避免强解包崩溃。
  private var shareURL: URL {
    URL(string: "https://www.bilibili.com/video/\(detail.bvid)")
      ?? URL(string: "https://www.bilibili.com")!
  }
}

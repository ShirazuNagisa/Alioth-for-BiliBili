import AliothDesignSystem
import SwiftUI

/// 番剧 / 影视分类（`season_type`）。
///
/// 内核索引接口用 `category` 表示 `season_type`，这里集中维护六个入口，
/// 避免各页面各写一份数字。
struct BangumiCategory: Identifiable, Hashable, Sendable {
  /// `season_type`：1 番剧、4 国创、2 电影、5 剧集、7 综艺、3 纪录片。
  let id: Int
  let title: String
  let systemImage: String

  static let all: [BangumiCategory] = [
    BangumiCategory(id: 1, title: "番剧", systemImage: "tv"),
    BangumiCategory(id: 4, title: "国创", systemImage: "paintpalette"),
    BangumiCategory(id: 2, title: "电影", systemImage: "popcorn"),
    BangumiCategory(id: 5, title: "剧集", systemImage: "rectangle.stack"),
    BangumiCategory(id: 7, title: "综艺", systemImage: "mic"),
    BangumiCategory(id: 3, title: "纪录片", systemImage: "camera"),
  ]

  static func find(_ id: Int) -> BangumiCategory? {
    all.first { $0.id == id }
  }
}

/// 竖版海报卡片：3:4 封面 + 标题 + 更新信息。
///
/// 番剧 / 影视封面是竖版，不能复用 16:9 的 `VideoCard`；尺寸不写死高度，
/// 由固定宽度和 `aspectRatio` 推出来。
struct SeasonPosterCard: View {
  let model: SeasonCardModel
  /// nil 表示填满网格列宽；横向轨道传固定宽度。
  let width: CGFloat?

  init(model: SeasonCardModel, width: CGFloat? = 132) {
    self.model = model
    self.width = width
  }

  var body: some View {
    if let width {
      content.frame(width: width, alignment: .leading)
    } else {
      content.frame(maxWidth: .infinity, alignment: .leading)
    }
  }

  private var content: some View {
    VStack(alignment: .leading, spacing: Spacing.s) {
      ArtworkImage(url: model.coverURL)
        .aspectRatio(3.0 / 4.0, contentMode: .fit)
        .clipShape(.rect(cornerRadius: CornerRadius.card, style: .continuous))
        .overlay(alignment: .topLeading) {
          if let badge = model.badge, !badge.isEmpty {
            Badge(badge, style: .accent)
              .padding(Spacing.s)
          }
        }

      VStack(alignment: .leading, spacing: Spacing.xxs) {
        Text(verbatim: model.title)
          .font(.subheadline)
          .foregroundStyle(Color.primary)
          .lineLimit(2)
          .multilineTextAlignment(.leading)
        if let subtitle = model.subtitle, !subtitle.isEmpty {
          Text(verbatim: subtitle)
            .font(.caption)
            .foregroundStyle(Color.secondary)
            .lineLimit(1)
        } else if let label = model.labels.first {
          Text(verbatim: label)
            .font(.caption)
            .foregroundStyle(Color.secondary)
            .lineLimit(1)
        }
      }
    }
    .contentShape(Rectangle())
    .accessibilityElement(children: .combine)
    .accessibilityLabel(Text(verbatim: accessibilityText))
  }

  private var accessibilityText: String {
    [model.title, model.subtitle, model.labels.first]
      .compactMap { $0 }
      .filter { !$0.isEmpty }
      .joined(separator: " · ")
  }
}

/// 横向海报轨道。数据、加载态、错误态都由调用方给。
struct SeasonRail: View {
  let items: [SeasonCardModel]
  let isLoading: Bool
  let errorMessage: String?
  /// 是否完成过一次加载；false 时首屏铺骨架，避免先闪「暂无内容」。
  let hasLoaded: Bool
  let onRetry: () -> Void

  @Environment(\.dynamicTypeSize) private var dynamicTypeSize

  init(
    items: [SeasonCardModel],
    isLoading: Bool,
    errorMessage: String?,
    hasLoaded: Bool = true,
    onRetry: @escaping () -> Void
  ) {
    self.items = items
    self.isLoading = isLoading
    self.errorMessage = errorMessage
    self.hasLoaded = hasLoaded
    self.onRetry = onRetry
  }

  var body: some View {
    Group {
      if items.isEmpty && (isLoading || !hasLoaded) {
        skeleton
      } else if items.isEmpty, let errorMessage {
        failure(errorMessage)
      } else if items.isEmpty {
        Text("暂无内容")
          .font(.footnote)
          .foregroundStyle(Color.secondary)
          .frame(maxWidth: .infinity, minHeight: 140)
      } else {
        VStack(alignment: .leading, spacing: Spacing.s) {
          rail
          if let errorMessage {
            failure(errorMessage)
          }
        }
      }
    }
  }

  private var rail: some View {
    ScrollView(.horizontal, showsIndicators: false) {
      LazyHStack(alignment: .top, spacing: Spacing.m) {
        ForEach(items) { item in
          NavigationLink(value: Route.season(id: item.id)) {
            SeasonPosterCard(
              model: item, width: dynamicTypeSize.isAccessibilitySize ? 220 : 132)
          }
          .buttonStyle(.plain)
        }
      }
    }
  }

  private var skeleton: some View {
    ScrollView(.horizontal, showsIndicators: false) {
      HStack(alignment: .top, spacing: Spacing.m) {
        ForEach(0..<4, id: \.self) { _ in
          SeasonPosterCardSkeleton()
        }
      }
    }
    .accessibilityHidden(true)
  }

  private func failure(_ message: String) -> some View {
    HStack(spacing: Spacing.m) {
      Image(systemName: "wifi.exclamationmark")
        .foregroundStyle(Color.secondary)
      Text(message)
        .font(.footnote)
        .foregroundStyle(Color.secondary)
        .lineLimit(2)
      Spacer(minLength: Spacing.s)
      Button("重试", action: onRetry)
        .font(.footnote)
    }
    .padding(Spacing.m)
    .frame(maxWidth: .infinity, minHeight: 96, alignment: .leading)
    .background(
      Color.secondary.opacity(0.08),
      in: .rect(cornerRadius: CornerRadius.control, style: .continuous)
    )
  }
}

/// 海报骨架，版式与 `SeasonPosterCard` 一致，替换时不跳版。
struct SeasonPosterCardSkeleton: View {
  let width: CGFloat?

  init(width: CGFloat? = 132) {
    self.width = width
  }

  var body: some View {
    if let width {
      content.frame(width: width, alignment: .leading)
    } else {
      content.frame(maxWidth: .infinity, alignment: .leading)
    }
  }

  private var content: some View {
    VStack(alignment: .leading, spacing: Spacing.s) {
      Color.secondary.opacity(0.12)
        .aspectRatio(3.0 / 4.0, contentMode: .fit)
        .clipShape(.rect(cornerRadius: CornerRadius.card, style: .continuous))
      VStack(alignment: .leading, spacing: Spacing.xxs) {
        Text(verbatim: "Placeholder placeholder")
          .font(.subheadline)
          .lineLimit(2)
        Text(verbatim: "Placeholder")
          .font(.caption)
      }
    }
    .redacted(reason: .placeholder)
  }
}

// MARK: - 预览

#Preview("海报卡片") {
  NavigationStack {
    ScrollView {
      SeasonRail(
        items: [
          SeasonCardModel(
            id: 1,
            title: "示例番剧标题",
            coverURL: PreviewFixtures.artworkURLs[0],
            subtitle: "更新至第 12 话",
            badge: "会员专享",
            labels: ["连载中"]
          ),
          SeasonCardModel(
            id: 2,
            title: "另一部示例作品",
            coverURL: PreviewFixtures.artworkURLs[1],
            subtitle: "全 24 话",
            labels: ["已完结"]
          ),
          SeasonCardModel(
            id: 3,
            title: "没有封面的示例",
            subtitle: "2026 年 1 月"
          ),
        ],
        isLoading: false,
        errorMessage: nil,
        onRetry: {}
      )
      .padding(Spacing.l)
    }
  }
  .previewArtworkLoader()
}

#Preview("海报骨架") {
  ScrollView(.horizontal) {
    HStack(spacing: Spacing.m) {
      ForEach(0..<4, id: \.self) { _ in SeasonPosterCardSkeleton() }
    }
  }
  .padding(Spacing.l)
}

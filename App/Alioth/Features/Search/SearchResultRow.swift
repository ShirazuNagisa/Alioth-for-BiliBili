import AliothDesignSystem
import SwiftUI

/// 视频结果行：16:9 缩略图 + 时长角标 + 标题 / UP 主 / 播放量。
///
/// 行本身不含导航；`SearchView` 用 `NavigationLink(value:)` 包住它，
/// 这样 `#Preview` 不需要注册 `Route` 目的地。
struct SearchVideoRow: View {
  let card: VideoCardModel
  @Environment(\.dynamicTypeSize) private var dynamicTypeSize

  var body: some View {
    Group {
      if dynamicTypeSize.isAccessibilitySize {
        VStack(alignment: .leading, spacing: Spacing.s) {
          thumbnail
          info
        }
      } else {
        HStack(alignment: .top, spacing: Spacing.m) {
          thumbnail
          info
          Spacer(minLength: 0)
        }
      }
    }
    .padding(.vertical, Spacing.s)
    .contentShape(Rectangle())
    .accessibilityElement(children: .combine)
    .accessibilityLabel(Text(verbatim: accessibilityText))
  }

  private var info: some View {
    VStack(alignment: .leading, spacing: Spacing.xs) {
      Text(verbatim: card.title)
        .font(.subheadline.weight(.medium))
        .foregroundStyle(Color.primary)
        .lineLimit(dynamicTypeSize.isAccessibilitySize ? 4 : 2)
        .multilineTextAlignment(.leading)
      if !card.authorName.isEmpty {
        Text(verbatim: card.authorName)
          .font(.caption)
          .foregroundStyle(Color.secondary)
          .lineLimit(1)
      }
      if let stats = statsText {
        Text(verbatim: stats)
          .font(.caption)
          .foregroundStyle(Color.secondary)
          .lineLimit(1)
      }
    }
  }

  private var thumbnail: some View {
    ArtworkImage(url: card.coverURL)
      .frame(
        width: dynamicTypeSize.isAccessibilitySize ? 160 : 120,
        height: (dynamicTypeSize.isAccessibilitySize ? 160 : 120) / Sizing.coverAspectRatio)
      .clipShape(.rect(cornerRadius: CornerRadius.control, style: .continuous))
      .overlay(alignment: .bottomTrailing) {
        if let duration = DurationFormatter.string(from: card.duration) {
          Text(verbatim: duration)
            .font(.caption2)
            .monospacedDigit()
            .foregroundStyle(Color.white)
            .padding(.horizontal, Spacing.xs)
            .padding(.vertical, 1)
            .background(Color.black.opacity(0.55), in: Capsule())
            .padding(Spacing.xs)
        }
      }
  }

  /// 播放量与弹幕数；来源没给就整段隐藏，不显示「0」冒充。
  private var statsText: String? {
    var parts: [String] = []
    if let views = CountFormatter.string(from: card.views) {
      parts.append("\(views) 播放")
    }
    if let danmaku = CountFormatter.string(from: card.danmakuCount) {
      parts.append("\(danmaku) 弹幕")
    }
    return parts.isEmpty ? nil : parts.joined(separator: " · ")
  }

  private var accessibilityText: String {
    var parts = [card.title]
    if !card.authorName.isEmpty { parts.append(card.authorName) }
    if let stats = statsText { parts.append(stats) }
    if let duration = DurationFormatter.string(from: card.duration) { parts.append(duration) }
    return parts.joined(separator: " · ")
  }
}

/// 用户结果行：头像 + 昵称 + 等级/粉丝摘要，直播中带角标。
struct SearchPersonRow: View {
  let person: SearchPersonModel

  var body: some View {
    HStack(spacing: Spacing.m) {
      AvatarView(url: person.avatarURL, size: .large)
      VStack(alignment: .leading, spacing: Spacing.xxs) {
        HStack(spacing: Spacing.s) {
          Text(verbatim: displayName)
            .font(.subheadline.weight(.medium))
            .foregroundStyle(Color.primary)
            .lineLimit(1)
          if person.isLive {
            Badge(
              String(localized: "直播中"),
              systemImage: "dot.radiowaves.left.and.right", style: .accent)
          }
        }
        if !person.meta.isEmpty {
          Text(verbatim: person.meta)
            .font(.caption)
            .foregroundStyle(Color.secondary)
            .lineLimit(2)
        }
      }
      Spacer(minLength: 0)
    }
    .padding(.vertical, Spacing.s)
    .contentShape(Rectangle())
    .accessibilityElement(children: .combine)
  }

  /// 来源没给昵称时的通用占位，不是编造的用户名。
  private var displayName: String {
    person.name.isEmpty ? String(localized: "UP 主") : person.name
  }
}

/// 番剧 / 影视 / 直播 / 专栏 / 外链的行式结果。
struct SearchLinkRow: View {
  let link: SearchLinkModel
  @Environment(\.dynamicTypeSize) private var dynamicTypeSize

  var body: some View {
    Group {
      if dynamicTypeSize.isAccessibilitySize {
        VStack(alignment: .leading, spacing: Spacing.s) {
          cover
          info
        }
      } else {
        HStack(alignment: .top, spacing: Spacing.m) {
          cover
          info
          Spacer(minLength: 0)
        }
      }
    }
    .padding(.vertical, Spacing.s)
    .contentShape(Rectangle())
    .accessibilityElement(children: .combine)
  }

  private var info: some View {
    VStack(alignment: .leading, spacing: Spacing.xs) {
      HStack(spacing: Spacing.s) {
        Text(verbatim: link.title)
          .font(.subheadline.weight(.medium))
          .foregroundStyle(Color.primary)
          .lineLimit(dynamicTypeSize.isAccessibilitySize ? 3 : 2)
          .multilineTextAlignment(.leading)
        if isLive {
          Badge(
            String(localized: "直播"),
            systemImage: "dot.radiowaves.left.and.right", style: .accent)
        }
      }
      if !link.description.isEmpty {
        Text(verbatim: link.description)
          .font(.caption)
          .foregroundStyle(Color.secondary)
          .lineLimit(dynamicTypeSize.isAccessibilitySize ? 3 : 2)
      }
    }
  }

  private var isLive: Bool {
    if case .room = link.kind { return true }
    return false
  }

  @ViewBuilder private var cover: some View {
    if let url = link.coverURL {
      ArtworkImage(url: url)
        .frame(
          width: dynamicTypeSize.isAccessibilitySize ? 140 : 96,
          height: (dynamicTypeSize.isAccessibilitySize ? 140 : 96) / Sizing.coverAspectRatio)
        .clipShape(.rect(cornerRadius: CornerRadius.control, style: .continuous))
    } else {
      Image(systemName: symbol)
        .font(.title3)
        .foregroundStyle(Color.secondary)
        .frame(
          width: dynamicTypeSize.isAccessibilitySize ? 140 : 96,
          height: (dynamicTypeSize.isAccessibilitySize ? 140 : 96) / Sizing.coverAspectRatio)
        .background(
          Color.secondary.opacity(0.12),
          in: .rect(cornerRadius: CornerRadius.control, style: .continuous))
        .accessibilityHidden(true)
    }
  }

  private var symbol: String {
    switch link.kind {
    case .season: return "play.tv"
    case .room: return "dot.radiowaves.left.and.right"
    case .creator: return "person.crop.circle"
    case .article: return "doc.text"
    case .video: return "play.rectangle"
    case .web: return "safari"
    case .unsupported: return "questionmark.square.dashed"
    }
  }
}

/// 首屏骨架行：版式与 `SearchVideoRow` 对齐，替换时不跳版。
struct SearchRowSkeleton: View {
  var body: some View {
    HStack(alignment: .top, spacing: Spacing.m) {
      Color.secondary.opacity(0.12)
        .frame(width: 120, height: 120 / Sizing.coverAspectRatio)
        .clipShape(.rect(cornerRadius: CornerRadius.control, style: .continuous))
      VStack(alignment: .leading, spacing: Spacing.s) {
        Text(verbatim: "Placeholder title that spans two lines")
          .font(.subheadline)
          .lineLimit(2)
        Text(verbatim: "Placeholder creator")
          .font(.caption)
        Text(verbatim: "Placeholder stats")
          .font(.caption)
      }
      Spacer(minLength: 0)
    }
    .redacted(reason: .placeholder)
    .padding(.vertical, Spacing.s)
    .accessibilityHidden(true)
  }
}

// MARK: - 预览

#Preview("结果行") {
  ScrollView {
    VStack(spacing: 0) {
      SearchVideoRow(card: PreviewFixtures.videos[0])
      Divider()
      SearchPersonRow(
        person: SearchPersonModel(
          mid: 2,
          name: "示例 UP 主",
          avatarURL: PreviewFixtures.artworkURLs[1],
          meta: "Lv.6 · 12.3 万 粉丝 · 240 个视频",
          liveRoomID: 3))
      Divider()
      SearchLinkRow(
        link: SearchLinkModel(
          id: "s1", kind: .season(1), title: "示例番剧",
          coverURL: PreviewFixtures.artworkURLs[2], description: "番剧 · 更新至第 12 话 · 2026 年"))
      Divider()
      SearchRowSkeleton()
    }
    .padding(.horizontal, Spacing.l)
  }
  .previewArtworkLoader()
}

import AliothDesignSystem
import SwiftUI

/// 动态配图宫格。
///
/// 布局按张数走常见排法：1 张单图 16:9，2 / 4 张两列，其余三列方形。
/// 点任意一张打开全屏 `TabView` 画廊（不引第三方库）；空数组调用方不会创建本视图。
struct DynamicImageGrid: View {
  let pictures: [DynamicPicture]
  /// 转发带里用更小的单图，避免把正文挤出去。
  var compact = false

  @State private var selection: GallerySelection?

  private var columns: [GridItem] {
    let count = pictures.count == 2 || pictures.count == 4 ? 2 : 3
    return Array(repeating: GridItem(.flexible(), spacing: Spacing.xs), count: count)
  }

  var body: some View {
    content
      .fullScreenCover(item: $selection) { selection in
        DynamicGallery(pictures: pictures, startIndex: selection.index)
      }
  }

  @ViewBuilder private var content: some View {
    if pictures.count == 1, let picture = pictures.first {
      Button {
        selection = GallerySelection(index: 0)
      } label: {
        ArtworkImage(url: picture.url, placeholderSystemImage: "photo")
          .aspectRatio(Sizing.coverAspectRatio, contentMode: .fit)
          .frame(maxWidth: compact ? 220 : .infinity)
          .clipShape(.rect(cornerRadius: CornerRadius.control, style: .continuous))
      }
      .buttonStyle(.plain)
      .accessibilityLabel("图片 1，共 \(pictures.count) 张")
    } else {
      LazyVGrid(columns: columns, spacing: Spacing.xs) {
        ForEach(Array(pictures.enumerated()), id: \.element.id) { index, picture in
          Button {
            selection = GallerySelection(index: index)
          } label: {
            ArtworkImage(url: picture.url, placeholderSystemImage: "photo")
              .aspectRatio(1, contentMode: .fit)
              .clipShape(.rect(cornerRadius: CornerRadius.badge, style: .continuous))
          }
          .buttonStyle(.plain)
          .accessibilityLabel("图片 \(index + 1)，共 \(pictures.count) 张")
        }
      }
    }
  }

  /// 画廊选择。每次点击都重新赋值，同一个 index 也能再次呈现。
  private struct GallerySelection: Identifiable {
    let index: Int
    var id: Int { index }
  }
}

/// 全屏图片画廊：左右翻页，顶部显示序号与关闭按钮。
struct DynamicGallery: View {
  let pictures: [DynamicPicture]

  @State private var index: Int
  @Environment(\.dismiss) private var dismiss

  init(pictures: [DynamicPicture], startIndex: Int) {
    self.pictures = pictures
    _index = State(initialValue: min(max(0, startIndex), max(0, pictures.count - 1)))
  }

  var body: some View {
    ZStack(alignment: .top) {
      Color.black.ignoresSafeArea()

      TabView(selection: $index) {
        ForEach(Array(pictures.enumerated()), id: \.element.id) { offset, picture in
          ArtworkImage(
            url: picture.url, contentMode: .fit, placeholderSystemImage: "photo",
            accessibilityLabel: "图片 \(offset + 1) / \(pictures.count)")
            .tag(offset)
        }
      }
      .tabViewStyle(.page(indexDisplayMode: .never))
      .ignoresSafeArea()

      HStack {
        Text(verbatim: "\(index + 1) / \(pictures.count)")
          .font(.footnote)
          .monospacedDigit()
          .foregroundStyle(.white)
        Spacer(minLength: 0)
        Button {
          dismiss()
        } label: {
          Image(systemName: "xmark")
            .font(.body.weight(.semibold))
            .foregroundStyle(.white)
            .frame(width: Sizing.minTapTarget, height: Sizing.minTapTarget)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("关闭")
      }
      .padding(.horizontal, Spacing.l)
      .padding(.top, Spacing.s)
    }
    .statusBarHidden()
  }
}

/// 动态附件卡：视频 / 合集 / 番剧的统一小卡。
///
/// 目的地只有 `Route.video` / `Route.season` 两种能点；课程、剧集等没有对应路由时
/// 只展示不可点（`DynamicDestination.unavailable` 的映射规则在 `DynamicMapper`）。
struct DynamicAttachmentRow: View {
  let attachment: DynamicAttachment

  var body: some View {
    if let route {
      NavigationLink(value: route) { card }
        .buttonStyle(.plain)
    } else {
      card
    }
  }

  private var route: Route? {
    switch attachment.destination {
    case .video(let bvid, let cid):
      return .video(bvid: bvid, cid: cid)
    case .season(let id):
      return .season(id: id)
    case .unavailable:
      return nil
    }
  }

  private var card: some View {
    HStack(alignment: .top, spacing: Spacing.m) {
      cover
      VStack(alignment: .leading, spacing: Spacing.xs) {
        Text(verbatim: attachment.title)
          .font(.subheadline)
          .foregroundStyle(.primary)
          .lineLimit(2)
          .multilineTextAlignment(.leading)
        HStack(spacing: Spacing.s) {
          if let badge = attachment.badge, !badge.isEmpty {
            Badge(badge, style: .accent)
          }
          if let plays = attachment.playsText, !plays.isEmpty {
            metric("play.fill", plays)
          }
          if let danmaku = attachment.danmakuText, !danmaku.isEmpty {
            metric("text.bubble", danmaku)
          }
        }
      }
      Spacer(minLength: 0)
    }
    .padding(Spacing.s)
    .frame(maxWidth: .infinity, alignment: .leading)
    .background(
      Color.secondary.opacity(0.08),
      in: .rect(cornerRadius: CornerRadius.control, style: .continuous)
    )
    .contentShape(Rectangle())
    .accessibilityElement(children: .combine)
  }

  private var cover: some View {
    ArtworkImage(url: attachment.coverURL, placeholderSystemImage: "play.rectangle")
      .aspectRatio(Sizing.coverAspectRatio, contentMode: .fit)
      .frame(width: 120)
      .clipShape(.rect(cornerRadius: CornerRadius.badge, style: .continuous))
      .overlay(alignment: .bottomTrailing) {
        if let duration = attachment.durationText, !duration.isEmpty {
          Text(verbatim: duration)
            .font(.caption2)
            .monospacedDigit()
            .foregroundStyle(.white)
            .padding(.horizontal, Spacing.xs)
            .padding(.vertical, Spacing.xxs)
            .background(Color.black.opacity(0.55), in: Capsule())
            .padding(Spacing.xs)
            .accessibilityHidden(true)
        }
      }
  }

  private func metric(_ systemImage: String, _ text: String) -> some View {
    HStack(spacing: Spacing.xxs) {
      Image(systemName: systemImage)
      Text(verbatim: text)
        .monospacedDigit()
    }
    .font(.caption2)
    .foregroundStyle(.secondary)
  }
}

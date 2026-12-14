import AliothDesignSystem
import SwiftUI
import UIKit

/// 一条动态的卡片。
///
/// 只展示接口真实给到的内容：作者、发布时间/动作、正文、配图、附件、转发与互动数；
/// 任一字段缺失就从布局里消失，不补占位文案。
struct DynamicCard: View {
  let model: DynamicCardModel

  var body: some View {
    VStack(alignment: .leading, spacing: Spacing.m) {
      header
      if let title = model.title, !title.isEmpty {
        Text(verbatim: title)
          .font(.headline)
          .foregroundStyle(.primary)
          .fixedSize(horizontal: false, vertical: true)
      }
      if !model.body.isEmpty {
        Text(verbatim: model.body)
          .font(.subheadline)
          .foregroundStyle(.primary)
          .fixedSize(horizontal: false, vertical: true)
      }
      if !model.pictures.isEmpty {
        DynamicImageGrid(pictures: model.pictures)
      }
      if let attachment = model.attachment {
        DynamicAttachmentRow(attachment: attachment)
      }
      if let repost = model.repost {
        DynamicRepostBand(repost: repost)
      }
      stats
    }
    .padding(Spacing.l)
    .frame(maxWidth: .infinity, alignment: .leading)
    .background(
      Color(.secondarySystemBackground),
      in: .rect(cornerRadius: CornerRadius.card, style: .continuous)
    )
  }

  // MARK: - 头部

  private var header: some View {
    VStack(alignment: .leading, spacing: Spacing.xxs) {
      DynamicAuthorRow(author: model.author)
      if !model.publishedText.isEmpty {
        Text(verbatim: model.publishedText)
          .font(.caption)
          .foregroundStyle(.secondary)
          .lineLimit(1)
          // 时间行与昵称左对齐（头像宽度 + 间距），不要缩进到头像正下方。
          .padding(.leading, Sizing.avatarMedium + Spacing.s)
      }
    }
  }

  // MARK: - 互动数

  @ViewBuilder private var stats: some View {
    if model.forwardCount != nil || model.commentCount != nil || model.likeCount != nil {
      HStack(spacing: Spacing.xl) {
        if let count = model.forwardCount {
          metric(
            "arrow.turn.up.right", CountFormatter.string(from: count),
            label: String(localized: "转发"))
        }
        if let count = model.commentCount {
          metric(
            "bubble.left", CountFormatter.string(from: count), label: String(localized: "评论"))
        }
        if let count = model.likeCount {
          metric(
            model.isLiked ? "hand.thumbsup.fill" : "hand.thumbsup",
            CountFormatter.string(from: count),
            label: model.isLiked ? String(localized: "取消点赞") : String(localized: "点赞"),
            tint: model.isLiked ? Color.accentColor : Color.secondary
          )
        }
        Spacer(minLength: 0)
      }
      .font(.caption)
    }
  }

  private func metric(
    _ systemImage: String, _ text: String, label: String, tint: Color = Color.secondary
  ) -> some View {
    HStack(spacing: Spacing.xs) {
      Image(systemName: systemImage)
      Text(verbatim: text)
        .monospacedDigit()
    }
    .foregroundStyle(tint)
    .accessibilityElement(children: .combine)
    .accessibilityLabel(Text(verbatim: label))
    .accessibilityValue(Text(verbatim: text))
  }
}

/// 作者行：头像 + 昵称。可跳转时整行包成 `NavigationLink` 去 UP 主空间。
///
/// mid 缺失、账号受限（内核 `authorNavigable == false`）或上游已注销时只展示不可点。
struct DynamicAuthorRow: View {
  let author: DynamicAuthor
  var size: AvatarView.Size = .medium

  var body: some View {
    if let route {
      NavigationLink(value: route) { label }
        .buttonStyle(.plain)
    } else {
      label
    }
  }

  private var route: Route? {
    guard author.isNavigable, let mid = author.id, mid > 0 else { return nil }
    return .creator(mid: mid)
  }

  private var label: some View {
    HStack(spacing: Spacing.s) {
      AvatarView(url: author.avatarURL, size: size)
      if !author.name.isEmpty {
        Text(verbatim: author.name)
          .font(.subheadline.weight(.medium))
          .foregroundStyle(.primary)
          .lineLimit(1)
      }
    }
    .contentShape(Rectangle())
    .accessibilityElement(children: .combine)
  }
}

/// 转发内容带：原作者、原文、原配图、原附件。
///
/// 原动态被删 / 受限时适配层不会生成 `DynamicRepost`，整块随之消失。
struct DynamicRepostBand: View {
  let repost: DynamicRepost

  var body: some View {
    VStack(alignment: .leading, spacing: Spacing.s) {
      if let author = repost.author, !author.name.isEmpty {
        HStack(spacing: Spacing.s) {
          DynamicAuthorRow(author: author, size: .small)
          Spacer(minLength: 0)
          if let published = repost.publishedText, !published.isEmpty {
            Text(verbatim: published)
              .font(.caption2)
              .foregroundStyle(.secondary)
              .lineLimit(1)
          }
        }
      }
      if !repost.body.isEmpty {
        Text(verbatim: repost.body)
          .font(.footnote)
          .foregroundStyle(.primary)
          .fixedSize(horizontal: false, vertical: true)
      }
      if !repost.pictures.isEmpty {
        DynamicImageGrid(pictures: repost.pictures, compact: true)
      }
      if let attachment = repost.attachment {
        DynamicAttachmentRow(attachment: attachment)
      }
    }
    .padding(Spacing.m)
    .frame(maxWidth: .infinity, alignment: .leading)
    .background(
      Color.secondary.opacity(0.08),
      in: .rect(cornerRadius: CornerRadius.control, style: .continuous)
    )
  }
}

/// 首屏骨架卡片。纯色块，不做闪烁动画（列表本身已有刷新态，避免双重动效）。
struct DynamicCardSkeleton: View {
  var body: some View {
    VStack(alignment: .leading, spacing: Spacing.m) {
      HStack(spacing: Spacing.s) {
        Circle()
          .fill(Color.secondary.opacity(0.15))
          .frame(width: Sizing.avatarMedium, height: Sizing.avatarMedium)
        VStack(alignment: .leading, spacing: Spacing.xs) {
          bar(width: 96, height: 10)
          bar(width: 64, height: 8)
        }
      }
      bar(width: nil, height: 12)
      bar(width: nil, height: 12)
      bar(width: 180, height: 12)
    }
    .padding(Spacing.l)
    .frame(maxWidth: .infinity, alignment: .leading)
    .background(
      Color(.secondarySystemBackground),
      in: .rect(cornerRadius: CornerRadius.card, style: .continuous)
    )
    .accessibilityHidden(true)
  }

  private func bar(width: CGFloat?, height: CGFloat) -> some View {
    RoundedRectangle(cornerRadius: height / 2, style: .continuous)
      .fill(Color.secondary.opacity(0.12))
      .frame(maxWidth: width ?? .infinity)
      .frame(height: height)
  }
}

#Preview("动态卡片") {
  NavigationStack {
    ScrollView {
      VStack(spacing: Spacing.m) {
        ForEach(DynamicPreviewData.cards) { card in
          DynamicCard(model: card)
        }
      }
      .padding(Spacing.l)
    }
    .background(Color(.systemGroupedBackground))
    .navigationTitle("动态")
    .navigationDestination(for: Route.self) { _ in Text("目的地") }
  }
  .previewArtworkLoader()
}

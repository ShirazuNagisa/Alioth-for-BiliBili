import AliothDesignSystem
import SwiftUI

/// 单条评论。只负责展示与把动作回传，登录门控由父视图处理。
struct CommentRow: View {
  let comment: CommentModel
  let onLike: () -> Void
  let onReply: () -> Void
  /// 为 nil 时不显示「N 条回复」（楼中楼 sheet 内不需要再下钻）。
  let onShowReplies: (() -> Void)?

  var body: some View {
    HStack(alignment: .top, spacing: Spacing.m) {
      AvatarView(url: comment.authorAvatarURL, size: .medium)

      VStack(alignment: .leading, spacing: Spacing.xxs) {
        VStack(alignment: .leading, spacing: Spacing.xxs) {
          Text(verbatim: comment.authorName)
            .font(.footnote)
            .foregroundStyle(.secondary)
            .lineLimit(1)
          Text(verbatim: comment.content)
            .font(.subheadline)
            .fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .combine)

        meta

        if let onShowReplies, comment.replyCount > 0 {
          Button(action: onShowReplies) {
            Text(verbatim: String(localized: "\(comment.replyCount) 条回复"))
              .font(.caption)
              .foregroundStyle(.secondary)
              .monospacedDigit()
              .frame(minHeight: Sizing.minTapTarget)
              .contentShape(Rectangle())
          }
          .buttonStyle(.plain)
        }
      }
    }
    .padding(.horizontal, Spacing.l)
    .padding(.vertical, Spacing.s)
  }

  private var meta: some View {
    HStack(spacing: 0) {
      if let publishedAt = comment.publishedAt {
        Text(verbatim: RelativeDateFormatter.string(from: publishedAt))
          .font(.caption)
          .foregroundStyle(.secondary)
          .monospacedDigit()
          .padding(.trailing, Spacing.s)
      }

      Button(action: onReply) {
        Text("回复")
          .font(.caption)
          .foregroundStyle(.secondary)
          .frame(minWidth: Sizing.minTapTarget, minHeight: Sizing.minTapTarget)
          .contentShape(Rectangle())
      }
      .buttonStyle(.plain)
      .accessibilityLabel("回复")

      likeButton

      Spacer(minLength: 0)
    }
  }

  private var likeButton: some View {
    Button(action: onLike) {
      HStack(spacing: Spacing.xs) {
        Image(systemName: comment.isLiked == true ? "hand.thumbsup.fill" : "hand.thumbsup")
        if comment.likeCount > 0 {
          Text(verbatim: CountFormatter.string(from: comment.likeCount))
            .monospacedDigit()
        }
      }
      .font(.caption)
      .foregroundStyle(comment.isLiked == true ? Color.accentColor : Color.secondary)
      .frame(minWidth: Sizing.minTapTarget, minHeight: Sizing.minTapTarget, alignment: .leading)
      .contentShape(Rectangle())
    }
    .buttonStyle(.plain)
    .accessibilityLabel(comment.isLiked == true ? Text("取消点赞") : Text("点赞"))
    .accessibilityValue(Text(verbatim: CountFormatter.string(from: comment.likeCount)))
  }
}

#Preview("评论行") {
  VStack(spacing: 0) {
    CommentRow(
      comment: CommentPreviewData.topLevel[0],
      onLike: {}, onReply: {}, onShowReplies: {}
    )
    Divider().padding(.leading, Spacing.l + Sizing.avatarMedium + Spacing.m)
    CommentRow(
      comment: CommentPreviewData.nested[1],
      onLike: {}, onReply: {}, onShowReplies: nil
    )
  }
  .previewArtworkLoader()
}

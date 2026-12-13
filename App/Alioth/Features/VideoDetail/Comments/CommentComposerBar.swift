import AliothDesignSystem
import SwiftUI
import UIKit

/// 评论输入条。可以放在详情页底部，也可以放在楼中楼 sheet 的 `safeAreaInset`。
struct CommentComposerBar: View {
  let model: CommentsModel
  let isSignedIn: Bool
  let onRequireLogin: () -> Void

  @FocusState private var isFocused: Bool

  var body: some View {
    VStack(spacing: 0) {
      Divider()
      if isSignedIn {
        signedInBar
      } else {
        signInButton
      }
    }
    .background(.bar)
    .onChange(of: model.replyTarget) { _, target in
      if target != nil { isFocused = true }
    }
  }

  private var signedInBar: some View {
    VStack(alignment: .leading, spacing: Spacing.s) {
      if let target = model.replyTarget {
        HStack(spacing: Spacing.xs) {
          Text("回复 @\(target.authorName)")
            .font(.caption)
            .foregroundStyle(.secondary)
            .lineLimit(1)
          Spacer(minLength: Spacing.s)
          Button {
            model.replyTarget = nil
          } label: {
            Image(systemName: "xmark.circle.fill")
              .foregroundStyle(.secondary)
              .frame(minWidth: Sizing.minTapTarget, minHeight: Sizing.minTapTarget)
              .contentShape(Rectangle())
          }
          .buttonStyle(.plain)
          .accessibilityLabel("取消回复")
        }
      }

      HStack(alignment: .bottom, spacing: Spacing.s) {
        TextField("写评论…", text: draft, axis: .vertical)
          .lineLimit(1...4)
          .textFieldStyle(.plain)
          .focused($isFocused)
          .padding(.horizontal, Spacing.m)
          .padding(.vertical, Spacing.s)
          .background(
            Color(.secondarySystemBackground),
            in: RoundedRectangle(cornerRadius: CornerRadius.control, style: .continuous)
          )

        Button {
          Task { await model.send() }
        } label: {
          Image(systemName: "arrow.up.circle.fill")
            .font(.title2)
            .frame(minWidth: Sizing.minTapTarget, minHeight: Sizing.minTapTarget)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(!canSend)
        .accessibilityLabel("发送")
      }
    }
    .padding(.horizontal, Spacing.l)
    .padding(.vertical, Spacing.s)
  }

  private var signInButton: some View {
    Button {
      onRequireLogin()
    } label: {
      Text("登录后参与评论")
        .font(.subheadline)
        .frame(maxWidth: .infinity, minHeight: Sizing.minTapTarget)
        .contentShape(Rectangle())
    }
    .buttonStyle(.plain)
    .padding(.horizontal, Spacing.l)
    .padding(.vertical, Spacing.s)
  }

  private var draft: Binding<String> {
    Binding(
      get: { model.draft },
      set: { model.draft = $0 }
    )
  }

  private var canSend: Bool {
    !model.draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && !model.isSending
  }
}

#Preview("评论输入条") {
  let model = CommentPreviewData.model()
  return VStack {
    Spacer()
    CommentComposerBar(model: model, isSignedIn: true, onRequireLogin: {})
  }
  .environment(
    \.accountModel,
    AccountModel.preview(.signedIn(AccountSummary(uid: "2", name: "预览账号")))
  )
}

#Preview("回复状态") {
  let model = CommentPreviewData.model()
  model.replyTarget = CommentPreviewData.topLevel[0]
  return VStack {
    Spacer()
    CommentComposerBar(model: model, isSignedIn: true, onRequireLogin: {})
  }
  .environment(
    \.accountModel,
    AccountModel.preview(.signedIn(AccountSummary(uid: "2", name: "预览账号")))
  )
}

#Preview("未登录") {
  let model = CommentPreviewData.model(signedIn: false)
  return VStack {
    Spacer()
    CommentComposerBar(model: model, isSignedIn: false, onRequireLogin: {})
  }
  .environment(\.accountModel, AccountModel.preview(.guest))
}

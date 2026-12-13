import AliothDesignSystem
import SwiftUI

/// 楼中楼 sheet。自己建一个只走 `replies` 的 `CommentsModel`，
/// 支持分页、点赞与在楼内继续回复。
struct CommentRepliesSheet: View {
  @Environment(\.dismiss) private var dismiss

  private let onRequireLogin: () -> Void
  @State private var model: CommentsModel

  init(comments: CommentsModel, comment: CommentModel, onRequireLogin: @escaping () -> Void) {
    self.onRequireLogin = onRequireLogin
    _model = State(initialValue: comments.makeRepliesModel(root: comment.id))
  }

  var body: some View {
    NavigationStack {
      ScrollView {
        content
      }
      .safeAreaInset(edge: .bottom, spacing: 0) {
        CommentComposerBar(
          model: model, isSignedIn: model.isSignedIn, onRequireLogin: onRequireLogin)
      }
      .navigationTitle("回复")
      .navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarItem(placement: .topBarTrailing) {
          Button("关闭") { dismiss() }
        }
      }
      .task { await model.loadFirst() }
      .alert("无法完成操作", isPresented: actionError) {
        Button("好", role: .cancel) { model.clearError() }
      } message: {
        Text(verbatim: model.errorMessage ?? "")
      }
    }
    .presentationDetents([.medium, .large])
  }

  @ViewBuilder private var content: some View {
    if model.items.isEmpty {
      if model.isLoadFailure, let error = model.errorMessage {
        ContentUnavailableView {
          Label("无法加载评论", systemImage: "exclamationmark.bubble")
        } description: {
          Text(verbatim: error)
        } actions: {
          Button("重试") { Task { await model.refresh() } }
        }
        .padding(.vertical, Spacing.xl)
      } else if model.isFinished {
        ContentUnavailableView {
          Label("暂无评论", systemImage: "bubble.left")
        }
        .padding(.vertical, Spacing.xl)
      } else {
        ProgressView()
          .frame(maxWidth: .infinity)
          .padding(.vertical, Spacing.xxl)
      }
    } else {
      LazyVStack(spacing: 0) {
        ForEach(Array(model.items.enumerated()), id: \.element.id) { index, comment in
          CommentRow(
            comment: comment,
            onLike: { toggleLike(comment) },
            onReply: { reply(to: comment) },
            onShowReplies: nil
          )
          .onAppear {
            guard index == model.items.count - 1 else { return }
            Task { await model.loadMore() }
          }

          if index < model.items.count - 1 {
            Divider()
              .padding(.leading, Spacing.l + Sizing.avatarMedium + Spacing.m)
          }
        }

        if model.isLoadingMore {
          ProgressView()
            .controlSize(.small)
            .frame(maxWidth: .infinity)
            .padding(.vertical, Spacing.l)
        } else if model.isFinished {
          Text("没有更多了")
            .font(.caption)
            .foregroundStyle(.secondary)
            .frame(maxWidth: .infinity)
            .padding(.vertical, Spacing.l)
        }
      }
    }
  }

  private var actionError: Binding<Bool> {
    Binding(
      get: { model.errorMessage != nil && (!model.items.isEmpty || !model.isLoadFailure) },
      set: { if !$0 { model.clearError() } }
    )
  }

  private func toggleLike(_ comment: CommentModel) {
    guard model.isSignedIn else {
      onRequireLogin()
      return
    }
    Task { await model.setLike(comment, on: !(comment.isLiked ?? false)) }
  }

  private func reply(to comment: CommentModel) {
    guard model.isSignedIn else {
      onRequireLogin()
      return
    }
    model.beginReply(to: comment)
  }
}

#Preview("楼中楼") {
  let source = CommentPreviewData.model()
  return CommentRepliesSheet(
    comments: source, comment: CommentPreviewData.topLevel[0], onRequireLogin: {}
  )
  .environment(
    \.accountModel,
    AccountModel.preview(.signedIn(AccountSummary(uid: "2", name: "预览账号")))
  )
  .previewArtworkLoader()
}

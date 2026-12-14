import AliothDesignSystem
import SwiftUI

/// 视频详情页里的评论区。
///
/// 自己不滚动：外层详情页负责 `ScrollView`，这里只铺 `LazyVStack`。
/// 楼中楼 sheet 的状态也留在这里，详情页不需要知道。
struct CommentsList: View {
  let model: CommentsModel
  let onRequireLogin: () -> Void

  @State private var repliesRoot: CommentModel?
  @State private var pendingLogin = false

  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      header
      Divider()
      content
    }
    .task { await model.loadFirst() }
    .sheet(item: $repliesRoot, onDismiss: {
      if pendingLogin {
        pendingLogin = false
        onRequireLogin()
      }
    }) { comment in
      CommentRepliesSheet(comments: model, comment: comment) {
        // 先收起楼中楼，等它完全消失后再弹登录，避免两个 sheet 抢呈现。
        pendingLogin = true
        repliesRoot = nil
      }
    }
    .alert("无法完成操作", isPresented: actionError) {
      Button("好", role: .cancel) { model.clearError() }
    } message: {
      Text(verbatim: model.errorMessage ?? "")
    }
  }

  private var header: some View {
    HStack(alignment: .firstTextBaseline) {
      Text("评论")
        .font(.title3.weight(.semibold))
      Spacer()
      Menu {
        Picker("排序", selection: sortSelection) {
          Text("热门").tag(CommentSort.hot)
          Text("最新").tag(CommentSort.latest)
        }
        .pickerStyle(.inline)
      } label: {
        Label(sortTitle(model.sort), systemImage: "arrow.up.arrow.down")
          .font(.subheadline)
          .frame(minHeight: Sizing.minTapTarget)
          .contentShape(Rectangle())
      }
      .accessibilityLabel("排序")
    }
    .padding(.horizontal, Spacing.l)
    .padding(.vertical, Spacing.m)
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
        } description: {
          Text("来发表第一条评论吧")
        }
        .padding(.vertical, Spacing.xl)
      } else {
        ProgressView()
          .frame(maxWidth: .infinity)
          .padding(.vertical, Spacing.xxl)
      }
    } else {
      list
    }
  }

  private var list: some View {
    LazyVStack(spacing: 0) {
      ForEach(Array(model.items.enumerated()), id: \.element.id) { index, comment in
        CommentRow(
          comment: comment,
          onLike: { toggleLike(comment) },
          onReply: { reply(to: comment) },
          onShowReplies: comment.replyCount > 0 ? { repliesRoot = comment } : nil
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

      footer
    }
  }

  @ViewBuilder private var footer: some View {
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

  private var sortSelection: Binding<CommentSort> {
    Binding(
      get: { model.sort },
      set: { next in
        guard next != model.sort else { return }
        Task { await model.changeSort(next) }
      }
    )
  }

  private var actionError: Binding<Bool> {
    Binding(
      get: { model.errorMessage != nil && (!model.items.isEmpty || !model.isLoadFailure) },
      set: { if !$0 { model.clearError() } }
    )
  }

  private func sortTitle(_ sort: CommentSort) -> LocalizedStringKey {
    switch sort {
    case .hot: return "热门"
    case .latest: return "最新"
    }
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

#Preview("评论列表") {
  let model = CommentPreviewData.model()
  return ScrollView {
    CommentsList(model: model, onRequireLogin: {})
  }
  .environment(
    \.accountModel,
    AccountModel.preview(.signedIn(AccountSummary(uid: "2", name: "预览账号")))
  )
  .previewArtworkLoader()
}

#Preview("未登录") {
  let model = CommentPreviewData.model(signedIn: false)
  return ScrollView {
    CommentsList(model: model, onRequireLogin: {})
  }
  .environment(\.accountModel, AccountModel.preview(.guest))
  .previewArtworkLoader()
}

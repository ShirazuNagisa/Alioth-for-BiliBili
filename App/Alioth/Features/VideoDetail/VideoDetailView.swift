import AliothDesignSystem
import SwiftUI

/// 视频详情页：顶部 16:9 吸顶播放器 + 标题 / 互动 / 简介 / 评论。
///
/// 数据只依赖契约 `VideoDetailService` / `CommentService` / `PlaybackService`，
/// `#Preview` 可以完全脱离内核（见 `VideoDetailPreviewSupport.swift`）。
struct VideoDetailView: View {
  private enum Tab: Hashable {
    case intro
    case comments
  }

  let bvid: String
  let cid: Int64?

  @Environment(\.accountModel) private var account
  @Environment(\.playbackSession) private var playbackSession
  @Environment(\.playerExpansion) private var playerExpansion
  @State private var model: VideoDetailViewModel
  /// `#Preview` 没有 App 注入的会话时，用 mock 播放服务兜底。
  @State private var previewSession: PlaybackSession?
  @State private var comments: CommentsModel?
  @State private var tab: Tab = .intro
  @State private var showsLogin = false
  @State private var showsFavorite = false

  private let commentService: any CommentService

  init(bvid: String, cid: Int64?) {
    self.bvid = bvid
    self.cid = cid
    self.commentService = CommentServiceAdapter()
    _model = State(
      initialValue: VideoDetailViewModel(
        bvid: bvid, cid: cid, service: VideoDetailServiceAdapter()))
    _previewSession = State(initialValue: nil)
  }

  /// `#Preview` / 注入用：不碰内核。
  init(
    bvid: String, cid: Int64?, detailService: any VideoDetailService,
    playbackService: any PlaybackService, commentService: any CommentService
  ) {
    self.bvid = bvid
    self.cid = cid
    self.commentService = commentService
    _model = State(
      initialValue: VideoDetailViewModel(bvid: bvid, cid: cid, service: detailService))
    _previewSession = State(initialValue: PlaybackSession(service: playbackService))
  }

  // MARK: - 页面

  var body: some View {
    Group {
      if model.detail == nil, let message = model.errorMessage {
        failure(message)
      } else {
        page
      }
    }
    .navigationBarTitleDisplayMode(.inline)
    .toolbar(.visible, for: .navigationBar)
    .task {
      await model.load()
      await prepareCommentsIfNeeded()
    }
    .onChange(of: model.detail) { _, _ in
      Task { await prepareCommentsIfNeeded() }
    }
    .onChange(of: account?.status) { _, status in
      comments?.isSignedIn = status?.isSignedIn ?? false
    }
    .sheet(isPresented: $showsLogin, onDismiss: { Task { await reloadAfterLogin() } }) {
      NavigationStack {
        LoginView()
      }
    }
    .sheet(isPresented: $showsFavorite) {
      FavoriteFolderSheet(model: model)
    }
    .alert("无法完成操作", isPresented: actionErrorBinding) {
      Button("好", role: .cancel) { model.clearActionError() }
    } message: {
      Text(verbatim: model.actionError ?? "")
    }
  }

  private var page: some View {
    VStack(spacing: 0) {
      playerArea
      scroll
    }
    .safeAreaInset(edge: .bottom, spacing: 0) {
      if tab == .comments, let comments {
        CommentComposerBar(
          model: comments,
          isSignedIn: signedIn,
          onRequireLogin: { showsLogin = true })
      }
    }
  }

  // MARK: - 播放器（吸顶）

  private var playerArea: some View {
    playerContent
      .modifier(PlayerExpansionModifier(expansion: playerExpansion))
  }

  @ViewBuilder private var playerContent: some View {
    if let detail = model.detail, let page = model.currentPage, let session = playbackSession ?? previewSession {
      VideoPlayerView(
        request: request(detail: detail, page: page),
        session: session)
    } else if model.detail != nil, model.currentPage == nil {
      Color.black
        .overlay {
          Label("暂无可用视频源", systemImage: "play.slash")
            .font(.footnote)
            .foregroundStyle(Color.white)
        }
        .aspectRatio(Sizing.coverAspectRatio, contentMode: .fit)
        .frame(maxWidth: .infinity)
    } else {
      playerSkeleton
    }
  }

  /// 加载中：先占住 16:9，避免正文跳动；不铺满屏的大转圈。
  private var playerSkeleton: some View {
    ZStack {
      Color.black
      ProgressView()
        .tint(.white)
    }
    .aspectRatio(Sizing.coverAspectRatio, contentMode: .fit)
    .frame(maxWidth: .infinity)
    .accessibilityElement(children: .ignore)
    .accessibilityLabel(Text("视频加载中"))
  }

  // MARK: - 正文

  private var scroll: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: Spacing.l) {
        if let detail = model.detail {
          VideoDetailHeader(
            detail: detail,
            isFollowed: model.isFollowed,
            followerCount: model.followerCount,
            onToggleFollow: { requireSignedIn(then: toggleFollow) })

          VideoActionBar(
            detail: detail,
            engagement: model.engagement,
            onLike: { requireSignedIn(then: toggleLike) },
            onCoins: { count in requireSignedIn(then: { addCoins(count) }) },
            onFavorite: { requireSignedIn(then: favorite) }
          )

          tabPicker

          switch tab {
          case .intro:
            VideoIntroSection(
              detail: detail,
              currentPage: model.currentPage,
              onSelectPage: { model.select(page: $0) })
          case .comments:
            commentsContent
          }
        } else {
          loadingBody
        }
      }
      .padding(.horizontal, Spacing.l)
      .padding(.vertical, Spacing.l)
    }
    .scrollDismissesKeyboard(.interactively)
    .opacity(Double(playerExpansion?.progress ?? 1))
    .refreshable { await model.refresh() }
  }

  private var tabPicker: some View {
    Picker("内容", selection: $tab) {
      Text("简介").tag(Tab.intro)
      Text("评论").tag(Tab.comments)
    }
    .pickerStyle(.segmented)
  }

  @ViewBuilder private var commentsContent: some View {
    if let comments {
      CommentsList(model: comments, onRequireLogin: { showsLogin = true })
    } else if model.detail != nil {
      ContentUnavailableView {
        Label("无法加载评论", systemImage: "bubble.left")
      } description: {
        Text("缺少稿件编号")
      } actions: {
        Button("重试") { Task { await model.refresh() } }
      }
    } else {
      ProgressView()
        .frame(maxWidth: .infinity)
        .padding(.vertical, Spacing.xxl)
    }
  }

  private var loadingBody: some View {
    VStack(alignment: .leading, spacing: Spacing.m) {
      HStack(spacing: Spacing.s) {
        ProgressView()
          .controlSize(.small)
        Text("正在加载…")
          .font(.footnote)
          .foregroundStyle(Color.secondary)
      }

      VStack(alignment: .leading, spacing: Spacing.s) {
        RoundedRectangle(cornerRadius: CornerRadius.badge, style: .continuous)
          .fill(.quaternary)
          .frame(height: 22)
        RoundedRectangle(cornerRadius: CornerRadius.badge, style: .continuous)
          .fill(.quaternary)
          .frame(height: 22)
          .padding(.trailing, 72)
        RoundedRectangle(cornerRadius: CornerRadius.badge, style: .continuous)
          .fill(.quaternary)
          .frame(height: 14)
          .padding(.trailing, 140)
      }
      .accessibilityHidden(true)
    }
    .frame(maxWidth: .infinity, alignment: .leading)
  }

  private func failure(_ message: String) -> some View {
    ContentUnavailableView {
      Label("无法加载视频", systemImage: "wifi.exclamationmark")
    } description: {
      Text(verbatim: message)
    } actions: {
      Button("重试") { Task { await model.refresh() } }
    }
  }

  // MARK: - 动作

  private var signedIn: Bool { account?.status.isSignedIn ?? false }

  /// 未登录先弹登录 sheet；登录成功后由 sheet 的 `onDismiss` 统一刷新。
  private func requireSignedIn(then action: @escaping @MainActor () -> Void) {
    if signedIn {
      action()
    } else {
      showsLogin = true
    }
  }

  private func toggleLike() {
    Task { await model.setLike(!model.engagement.isLiked) }
  }

  private func addCoins(_ count: Int) {
    Task { await model.addCoins(count) }
  }

  private func toggleFollow() {
    Task { await model.toggleFollow() }
  }

  private func favorite() {
    showsFavorite = true
  }

  /// 登录 sheet 关闭后：刷新账号状态与详情（`engagement` / `isFollowed`）再次对齐。
  private func reloadAfterLogin() async {
    await account?.refresh()
    await model.refresh()
    await prepareCommentsIfNeeded()
  }

  // MARK: - 评论

  private func prepareCommentsIfNeeded() async {
    if let comments {
      comments.isSignedIn = signedIn
      return
    }
    guard let detail = model.detail,
      let aid = detail.aid ?? ArchiveNumber.av(detail.bvid)
    else { return }
    comments = CommentsModel(
      oid: aid, type: 1, service: commentService, isSignedIn: signedIn)
  }

  // MARK: - 绑定

  private var actionErrorBinding: Binding<Bool> {
    Binding(
      // 收藏夹 sheet 展示期间由 sheet 自己弹错，避免同一错误呈现两次。
      get: { model.actionError != nil && !showsFavorite },
      set: { if !$0 { model.clearActionError() } }
    )
  }

  // MARK: - 播放请求

  private func request(detail: VideoDetailModel, page: VideoPageModel) -> PlaybackRequest {
    PlaybackRequest(
      bvid: detail.bvid,
      cid: page.id,
      aid: detail.aid,
      title: playerTitle(detail: detail, page: page),
      author: detail.author?.name,
      coverURL: detail.coverURL
    )
  }

  /// 多 P 时把分 P 名拼进锁屏标题，单 P 保持原题。
  private func playerTitle(detail: VideoDetailModel, page: VideoPageModel) -> String {
    detail.pages.count > 1 ? "\(detail.title) · \(page.title)" : detail.title
  }
}

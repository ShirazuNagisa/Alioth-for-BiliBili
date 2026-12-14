import AliothDesignSystem
import SwiftUI

/// 动态页：未登录是登录引导，已登录是关注动态流。
///
/// 数据口径：`DynamicService`（内核 `/x/polymer/web-dynamic/v1/feed/all`），
/// 分页游标原样回传；每次请求都带上当前账号 UID，账号切换后页面自己清空重拉。
struct DynamicsView: View {
  @Environment(\.accountModel) private var account

  @State private var model: DynamicsViewModel
  @State private var showsLogin = false

  /// 真实实现：内核适配器。`@State` 只保留第一次构造的 ViewModel，
  /// 这里每次 init 新建适配器不会泄漏（适配器不持有外部引用）。
  init() {
    _model = State(initialValue: DynamicsViewModel(service: DynamicServiceAdapter()))
  }

  /// `#Preview` / 注入用：不碰内核。
  init(service: any DynamicService) {
    _model = State(initialValue: DynamicsViewModel(service: service))
  }

  private var uid: String? { account?.status.profile?.uid }

  var body: some View {
    content
      .navigationTitle("动态")
      .toolbarTitleDisplayMode(.inlineLarge)
      .accountToolbar()
      .task(id: uid) { await model.load(user: uid) }
      .sheet(
        isPresented: $showsLogin,
        onDismiss: {
          // 会话过期后重新登录，UID 可能没变；`.task(id:)` 不会重跑，这里补一次重拉。
          guard model.requiresSignIn, let uid else { return }
          Task { await model.refresh(user: uid) }
        }
      ) {
        NavigationStack { LoginView() }
      }
  }

  // MARK: - 内容

  @ViewBuilder private var content: some View {
    if account?.status.isSignedIn != true {
      guestState
    } else if model.requiresSignIn {
      signInRequiredState
    } else {
      feed
    }
  }

  private var feed: some View {
    ScrollView {
      LazyVStack(spacing: Spacing.m) {
        if model.items.isEmpty {
          placeholder
        } else {
          ForEach(model.items) { item in
            DynamicCard(model: item)
              .onAppear {
                // 最后一张出现时补下一页；`loadMore` 内部有游标 / 并发 / 末页三重保护。
                guard item.id == model.items.last?.id else { return }
                Task { await model.loadMore(user: uid) }
              }
          }
          footer
        }
      }
      .padding(.horizontal, Spacing.l)
      .padding(.vertical, Spacing.l)
    }
    .refreshable { await model.refresh(user: uid) }
  }

  /// 首屏：加载中铺骨架，失败整页报错，成功但为空显示空态。
  @ViewBuilder private var placeholder: some View {
    if model.isLoadFailure, let message = model.errorMessage {
      failureState(message)
    } else if !model.hasLoaded {
      skeleton
    } else if let message = model.errorMessage {
      failureState(message)
    } else {
      ContentUnavailableView("暂无动态", systemImage: "bolt.heart")
    }
  }

  private var skeleton: some View {
    VStack(spacing: Spacing.m) {
      ForEach(0..<4, id: \.self) { _ in
        DynamicCardSkeleton()
      }
    }
  }

  @ViewBuilder private var footer: some View {
    if let message = model.errorMessage {
      VStack(spacing: Spacing.s) {
        Text(verbatim: message)
          .font(.footnote)
          .foregroundStyle(.secondary)
          .multilineTextAlignment(.center)
        Button("重试") { Task { await retry() } }
      }
      .padding(.vertical, Spacing.l)
      .frame(maxWidth: .infinity)
    } else if model.isLoadingMore {
      ProgressView()
        .padding(.vertical, Spacing.l)
        .frame(maxWidth: .infinity)
    } else if model.isFinished {
      Text("没有更多了")
        .font(.footnote)
        .foregroundStyle(.secondary)
        .padding(.vertical, Spacing.l)
        .frame(maxWidth: .infinity)
    }
  }

  // MARK: - 状态页

  private var guestState: some View {
    ContentUnavailableView {
      Label("登录后查看动态", systemImage: "bolt.heart")
    } description: {
      Text("登录账号后可以查看动态。")
    } actions: {
      Button("登录") { showsLogin = true }
        .buttonStyle(.borderedProminent)
    }
  }

  /// 账号状态与钥匙串不一致（会话过期 / 账号被切换）：不展示任何旧数据，重新登录。
  private var signInRequiredState: some View {
    ContentUnavailableView {
      Label("登录后查看动态", systemImage: "person.crop.circle.badge.exclamationmark")
    } description: {
      Text(verbatim: model.errorMessage ?? String(localized: "请先登录"))
    } actions: {
      Button("登录") { showsLogin = true }
        .buttonStyle(.borderedProminent)
    }
  }

  private func failureState(_ message: String) -> some View {
    ContentUnavailableView {
      Label("无法加载内容", systemImage: "wifi.exclamationmark")
    } description: {
      Text(verbatim: message)
    } actions: {
      Button("重试") { Task { await model.refresh(user: uid) } }
    }
    .padding(.vertical, Spacing.xl)
  }

  // MARK: - 动作

  /// footer 的「重试」：第一页失败就重拉首页，翻页失败就接着补下一页。
  private func retry() async {
    if model.isLoadFailure {
      await model.refresh(user: uid)
    } else {
      await model.loadMore(user: uid)
    }
  }
}

// MARK: - 预览

@MainActor
private final class PreviewDynamicService: DynamicService {
  private let first: DynamicPage

  init(_ first: DynamicPage) {
    self.first = first
  }

  func page(offset: String?, user: String) async throws -> DynamicPage {
    // 第二页起直接给空页，预览里的翻页自然结束。
    offset == nil ? first : DynamicPage(items: [], nextOffset: nil)
  }
}

@MainActor
private final class PreviewFailingDynamicService: DynamicService {
  func page(offset: String?, user: String) async throws -> DynamicPage {
    throw DynamicServiceError.unavailable(String(localized: "网络连接已中断"))
  }
}

/// `#Preview` 用的动态 mock，完全不碰内核。
enum DynamicPreviewData {
  static let cards: [DynamicCardModel] = [
    DynamicCardModel(
      id: "preview-text",
      author: DynamicAuthor(
        id: 1, name: "示例 UP 主", avatarURL: PreviewFixtures.artworkURLs[0]),
      body: "动态页接上真实数据了：分页游标原样回传，配图点开是全屏画廊。",
      publishedText: "3 小时前 · 发布了动态",
      pictures: [
        DynamicPicture(
          id: "0-\(PreviewFixtures.artworkURLs[1])", url: PreviewFixtures.artworkURLs[1]),
        DynamicPicture(
          id: "1-\(PreviewFixtures.artworkURLs[2])", url: PreviewFixtures.artworkURLs[2]),
        DynamicPicture(
          id: "2-\(PreviewFixtures.artworkURLs[3])", url: PreviewFixtures.artworkURLs[3]),
      ],
      likeCount: 128,
      commentCount: 16,
      forwardCount: 3,
      isLiked: true
    ),
    DynamicCardModel(
      id: "preview-video",
      author: DynamicAuthor(
        id: 2, name: "投稿示例", avatarURL: PreviewFixtures.artworkURLs[4]),
      body: "这期讲并发与数据竞争，示例工程在评论区。",
      publishedText: "昨天 20:15 · 投稿了视频",
      attachment: DynamicAttachment(
        title: "Swift 6 并发从入门到跑通",
        coverURL: PreviewFixtures.artworkURLs[2],
        durationText: "18:42",
        playsText: "12.3万",
        danmakuText: "456",
        badge: "视频",
        destination: .video(bvid: "BV1preview001", cid: nil)
      ),
      likeCount: 96,
      commentCount: 8,
      forwardCount: 2
    ),
    DynamicCardModel(
      id: "preview-repost",
      author: DynamicAuthor(
        id: 3, name: "转发示例", avatarURL: PreviewFixtures.artworkURLs[5]),
      body: "把这条转一下。",
      publishedText: "2 天前 · 转发了动态",
      repost: DynamicRepost(
        author: DynamicAuthor(
          id: 4, name: "被转发的作者", avatarURL: PreviewFixtures.artworkURLs[1]),
        publishedText: "2 天前",
        body: "原动态的正文会完整保留在转发带里，配图也一起带过来。",
        pictures: [
          DynamicPicture(
            id: "0-\(PreviewFixtures.artworkURLs[3])", url: PreviewFixtures.artworkURLs[3])
        ],
        attachment: DynamicAttachment(
          title: "番剧：示例第 1 话",
          coverURL: PreviewFixtures.artworkURLs[0],
          durationText: "24:00",
          badge: "番剧",
          destination: .season(id: 1001)
        )
      ),
      likeCount: 7,
      commentCount: 0,
      forwardCount: 1
    ),
  ]
}

#Preview("未登录") {
  NavigationStack {
    DynamicsView(service: PreviewDynamicService(DynamicPage(items: DynamicPreviewData.cards)))
      .navigationDestination(for: Route.self) { _ in Text("目的地") }
  }
  .environment(\.accountModel, AccountModel.preview(.guest))
  .previewArtworkLoader()
}

#Preview("已登录 · 动态流") {
  NavigationStack {
    DynamicsView(service: PreviewDynamicService(DynamicPage(items: DynamicPreviewData.cards)))
      .navigationDestination(for: Route.self) { _ in Text("目的地") }
  }
  .environment(
    \.accountModel,
    AccountModel.preview(
      .signedIn(
        AccountSummary(
          uid: "2", name: "示例账号", avatarURL: PreviewFixtures.artworkURLs.first)
      )
    )
  )
  .previewArtworkLoader()
}

#Preview("已登录 · 加载失败") {
  NavigationStack {
    DynamicsView(service: PreviewFailingDynamicService())
      .navigationDestination(for: Route.self) { _ in Text("目的地") }
  }
  .environment(
    \.accountModel,
    AccountModel.preview(.signedIn(AccountSummary(uid: "2", name: "示例账号")))
  )
  .previewArtworkLoader()
}

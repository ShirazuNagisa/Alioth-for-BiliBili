#if DEBUG
  import AliothDesignSystem
  import SwiftUI
  import UIKit

  /// 播放器调试页：详情页还没做，用它拿**真实**视频做本轮实测。
  ///
  /// 数据来源是 `BiliAPI.shared.popular(1)` 的第一条；取不到就显示错误态，
  /// **不使用任何假视频或假进度**。
  struct PlayerDebugView: View {
    @State private var session = PlaybackSession(service: PlaybackServiceAdapter())
    @State private var request: PlaybackRequest?
    @State private var failure: String?

    var body: some View {
      NavigationStack {
        VStack(spacing: Spacing.l) {
          if let request {
            VideoPlayerView(request: request, session: session)
            Text(request.bvid)
              .font(.caption.monospacedDigit())
              .foregroundStyle(.secondary)
          } else if let failure {
            ContentUnavailableView(
              "取不到视频", systemImage: "exclamationmark.triangle", description: Text(failure))
          } else {
            ProgressView("正在取热门视频")
          }
          Spacer(minLength: 0)
        }
        .navigationTitle("播放器调试")
        .navigationBarTitleDisplayMode(.inline)
      }
      .task { await loadFirst() }
    }

    private func loadFirst() async {
      guard request == nil, failure == nil else { return }
      // 走内核 `FeedModel` 而不是直接调 `BiliAPI.shared.popular`：内核模型在 MainActor 上
      // 完成了跨 actor 的取值，直接从视图层拿 actor 隔离的 `Page<Video>` 会触发隔离告警。
      let feed = FeedModel()
      var lastError: String?
      // 账号仓库在启动后要一会儿才就绪，取流被判定「账号已切换」时重试几次。
      for _ in 0..<4 {
        await feed.load(.popular, reset: true)
        if let first = feed.videos.first {
          guard let cid = first.cid ?? first.pages?.first?.cid else {
            failure = "这条视频没有可播放的分 P"
            return
          }
          request = PlaybackRequest(
            bvid: first.bvid,
            cid: cid,
            aid: first.aid,
            title: first.title,
            author: first.owner?.name,
            coverURL: first.cover
          )
          return
        }
        lastError = feed.error
        try? await Task.sleep(for: .seconds(1.5))
      }
      failure = lastError ?? "热门列表是空的"
    }
  }

  /// 调试入口的根视图控制器。ObjC 启动器按名字取这个类，替换窗口根控制器。
  @objc(AliothPlayerDebugHostController)
  final class PlayerDebugHostController: UIViewController {
    override func viewDidLoad() {
      super.viewDidLoad()
      let host = UIHostingController(rootView: PlayerDebugView())
      addChild(host)
      host.view.frame = view.bounds
      host.view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
      view.addSubview(host.view)
      host.didMove(toParent: self)
    }
  }
#endif

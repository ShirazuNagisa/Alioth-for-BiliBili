import AliothDesignSystem
import SwiftUI
import UIKit

/// 首页：推荐 / 热门双列卡片网格。
///
/// 点卡片不再 push 详情，而是把卡片封面 frame 交给 `PlaybackSession` 展开全屏详情；
/// 收起时按设置收进 mini player 或回到这张卡片。
struct HomeView: View {
  @Binding private var path: [Route]
  @Environment(\.displayScale) private var displayScale
  @Environment(\.playbackSession) private var playback

  @State private var model: HomeViewModel
  /// 每张卡片封面的全局 frame。用非 Observable 的引用类型保存：
  /// 滚动时几何值持续变化，写它不能触发 HomeView.body 反复失效。
  @State private var frameStore = CardFrameStore()

  @Environment(\.dynamicTypeSize) private var dynamicTypeSize

  private var columns: [GridItem] {
    // 无障碍大字号下双列会把标题压成每列几个字；退回单列保证可读。
    let minimum = dynamicTypeSize.isAccessibilitySize ? 360.0 : Sizing.cardMinWidth
    return [GridItem(.adaptive(minimum: minimum), spacing: Spacing.l)]
  }

  init(path: Binding<[Route]>) {
    _path = path
    let feed = FeedModel()
    let adapter = FeedServiceAdapter(model: feed)
    _model = State(
      initialValue: HomeViewModel(feed: adapter, actions: VideoActionAdapter(feed: feed)))
  }

  /// `#Preview` / 注入用：不碰内核。
  init(path: Binding<[Route]>, feed: any FeedService, actions: any VideoActionService) {
    _path = path
    _model = State(initialValue: HomeViewModel(feed: feed, actions: actions))
  }

  var body: some View {
    ScrollView {
      VStack(spacing: Spacing.l) {
        shelfPicker
        content
      }
      .padding(.horizontal, Spacing.l)
      .padding(.vertical, Spacing.l)
    }
    .background { screenEdgeProbe }
    .navigationTitle("首页")
    .toolbarTitleDisplayMode(.inlineLarge)
    .accountToolbar()
    .refreshable { await model.refresh() }
    .task {
      // 让首帧布局先跑完，`screenEdges` 拿到真实像素再发第一次请求。
      await Task.yield()
      await model.load()
    }
    .navigationDestination(for: Route.self) { route in
      destination(for: route)
    }
    .sheet(item: shareBinding) { item in
      ShareSheet(url: item.url)
    }
    .alert("无法完成操作", isPresented: actionErrorBinding) {
      Button("好", role: .cancel) { model.clearActionError() }
    } message: {
      Text(model.actionError ?? "")
    }
  }

  // MARK: - 分栏

  private var shelfPicker: some View {
    Picker(
      "信息流",
      selection: Binding(
        get: { model.shelf },
        set: { next in
          model.setShelf(next)
          Task { await model.load() }
        })
    ) {
      Text("推荐").tag(FeedShelf.recommended)
      Text("热门").tag(FeedShelf.popular)
    }
    .pickerStyle(.segmented)
  }

  // MARK: - 内容

  @ViewBuilder private var content: some View {
    if model.items.isEmpty && (model.isLoading || !model.hasLoaded) {
      skeletonGrid
    } else if model.items.isEmpty, let message = model.errorMessage {
      failureState(message)
    } else if model.items.isEmpty {
      ContentUnavailableView("暂无内容", systemImage: "tray")
    } else {
      grid
      footer
    }
  }

  private var skeletonGrid: some View {
    LazyVGrid(columns: columns, spacing: Spacing.l) {
      ForEach(0..<6, id: \.self) { _ in
        VideoCardSkeleton()
      }
    }
    .accessibilityHidden(true)
  }

  private var grid: some View {
    LazyVGrid(columns: columns, spacing: Spacing.l) {
      ForEach(model.items) { item in
        card(for: item)
          .onAppear {
            guard item.id == model.items.last?.id else { return }
            Task { await model.loadMore() }
          }
      }
    }
  }

  private func card(for item: VideoCardModel) -> some View {
    let route = model.select(item)
    return VideoCard(
      model: item,
      menuActions: model.menuActions(for: item),
      onTap: route.map { _ in { openCard(item) } }
    )
    .background(
      GeometryReader { proxy in
        Color.clear
          .onAppear { frameStore.store(item.bvid, coverFrame(proxy.frame(in: .global))) }
          .onChange(of: proxy.frame(in: .global)) { _, next in
            frameStore.store(item.bvid, coverFrame(next))
          }
      }
    )
  }

  /// 点卡片：把卡片封面 frame 交给会话，展开视频详情。
  private func openCard(_ item: VideoCardModel) {
    guard let playback else { return }
    let frame = frameStore.frame(for: item.bvid)
    playback.expandDetail(
      request: PlaybackRequest(
        bvid: item.bvid,
        cid: item.cid ?? 0,
        aid: item.aid,
        title: item.title,
        author: item.authorName,
        coverURL: item.coverURL
      ),
      from: frame
    )
  }

  /// 卡片封面（16:9）在全局坐标里的 frame；卡片 frame 含下方文字，封面只取顶部。
  private func coverFrame(_ card: CGRect) -> CGRect {
    CGRect(
      x: card.minX,
      y: card.minY,
      width: card.width,
      height: card.width / Sizing.coverAspectRatio
    )
  }

  @ViewBuilder private var footer: some View {
    if let message = model.errorMessage {
      VStack(spacing: Spacing.s) {
        Text(message)
          .font(.footnote)
          .foregroundStyle(Color.secondary)
          .multilineTextAlignment(.center)
        Button("重试") { Task { await model.refresh() } }
      }
      .padding(.vertical, Spacing.l)
      .frame(maxWidth: .infinity)
    } else if model.isLoading {
      ProgressView()
        .padding(.vertical, Spacing.l)
        .frame(maxWidth: .infinity)
    } else if model.isFinished {
      Text("没有更多了")
        .font(.footnote)
        .foregroundStyle(Color.secondary)
        .padding(.vertical, Spacing.l)
        .frame(maxWidth: .infinity)
    }
  }

  private func failureState(_ message: String) -> some View {
    ContentUnavailableView {
      Label("无法加载内容", systemImage: "wifi.exclamationmark")
    } description: {
      Text(message)
    } actions: {
      Button("重试") { Task { await model.refresh() } }
    }
  }

  // MARK: - 路由

  private func destination(for route: Route) -> some View {
    RouteDestinationView(route: route)
  }

  // MARK: - 绑定

  private var shareBinding: Binding<HomeShareItem?> {
    Binding(
      get: { model.shareItem },
      set: { if $0 == nil { model.clearShareItem() } })
  }

  private var actionErrorBinding: Binding<Bool> {
    Binding(
      get: { model.actionError != nil },
      set: { if !$0 { model.clearActionError() } })
  }

  // MARK: - 屏幕像素

  /// 用 `GeometryReader` + `displayScale` 推算真实屏幕像素，**不读 `UIScreen.main.bounds`**。
  private var screenEdgeProbe: some View {
    GeometryReader { proxy in
      Color.clear
        .onAppear { pushScreenEdges(proxy.size) }
        .onChange(of: proxy.size) { _, size in pushScreenEdges(size) }
    }
  }

  private func pushScreenEdges(_ size: CGSize) {
    guard let sink = model.screenEdgeSink else { return }
    let width = size.width * displayScale
    let height = size.height * displayScale
    guard width > 0, height > 0 else { return }
    sink.updateScreenEdges(
      short: Int(min(width, height).rounded()), long: Int(max(width, height).rounded()))
  }
}

/// 系统分享面板。不引第三方。
private struct ShareSheet: UIViewControllerRepresentable {
  let url: URL

  func makeUIViewController(context: Context) -> UIActivityViewController {
    UIActivityViewController(activityItems: [url], applicationActivities: nil)
  }

  func updateUIViewController(_ controller: UIActivityViewController, context: Context) {}
}

// MARK: - 预览

@MainActor
private final class PreviewFeedService: FeedService {
  private var state: FeedSnapshot

  init(_ state: FeedSnapshot) { self.state = state }

  func refresh(_ shelf: FeedShelf) async {}
  func loadMore(_ shelf: FeedShelf) async {}
  func snapshot(_ shelf: FeedShelf) -> FeedSnapshot { state }
}

@MainActor
private final class PreviewActionService: VideoActionService {
  func addToWatchLater(bvid: String, aid: Int64?) async throws {}
  func removeFromWatchLater(bvid: String, aid: Int64?) async throws {}
  func dislike(bvid: String) async throws -> Bool { false }
}

#Preview("骨架态") {
  @Previewable @State var path: [Route] = []
  return NavigationStack(path: $path) {
    HomeView(
      path: $path,
      feed: PreviewFeedService(FeedSnapshot(isLoading: true)),
      actions: PreviewActionService()
    )
  }
  .previewArtworkLoader()
}

#Preview("有内容态") {
  @Previewable @State var path: [Route] = []
  return NavigationStack(path: $path) {
    HomeView(
      path: $path,
      feed: PreviewFeedService(FeedSnapshot(items: PreviewFixtures.videos)),
      actions: PreviewActionService()
    )
  }
  .previewArtworkLoader()
}

/// 卡片封面 frame 的旁路存储；不是 `@Observable`，滚动量测不会让首页失效。
@MainActor
private final class CardFrameStore {
  private var frames: [String: CGRect] = [:]

  func store(_ id: String, _ frame: CGRect) {
    frames[id] = frame
  }

  func frame(for id: String) -> CGRect {
    frames[id] ?? .zero
  }
}

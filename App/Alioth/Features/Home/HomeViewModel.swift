import AliothDesignSystem
import Foundation
import Observation

/// 待分享的链接（`UIActivityViewController` 的输入）。
struct HomeShareItem: Identifiable, Sendable {
  let url: URL
  var id: String { url.absoluteString }
}

/// 首页状态机。只依赖契约 `FeedService` / `VideoActionService`，
/// 因此 `#Preview` 可以用 mock 完全脱离内核。
@MainActor
@Observable
final class HomeViewModel {
  private let feed: any FeedService
  private let actions: any VideoActionService

  private(set) var items: [VideoCardModel] = []
  private(set) var shelf: FeedShelf = .recommended
  private(set) var isLoading = false
  private(set) var isFinished = false
  private(set) var errorMessage: String?
  /// 已经完成过一次加载尝试；首屏未加载时铺骨架。
  private(set) var hasLoaded = false
  /// 动作失败（未登录等）时给 `.alert` 的文案。
  private(set) var actionError: String?
  /// 长按菜单「分享」待呈现的链接。
  private(set) var shareItem: HomeShareItem?

  /// 分页防重复：`onAppear` 会在同一帧触发多次。
  private var isPaging = false

  init(feed: any FeedService, actions: any VideoActionService) {
    self.feed = feed
    self.actions = actions
  }

  /// 真实适配器才需要屏幕像素；mock 没有这个能力。
  ///
  /// 必须从**存活的** `feed` 上取，不能在视图里另存一份适配器引用：
  /// `HomeView` 的 `init` 会随父视图重绘反复执行，`@State` 只保留第一次的
  /// ViewModel，另存的适配器引用会指向一个已被丢弃的 `FeedModel`，
  /// 旋转屏幕后真实模型就收不到新的 `screenEdges` 了。
  var screenEdgeSink: FeedServiceAdapter? { feed as? FeedServiceAdapter }

  // MARK: - 加载

  /// 首次加载（已加载过就不重复拉）。
  func load() async {
    guard !hasLoaded, !isLoading else { return }
    isLoading = true
    await feed.refresh(shelf)
    apply(feed.snapshot(shelf))
  }

  /// 下拉刷新 / 错误重试：强制重拉第一页。
  func refresh() async {
    isLoading = true
    await feed.refresh(shelf)
    apply(feed.snapshot(shelf))
  }

  /// 滚动到底追加下一页。
  func loadMore() async {
    guard hasLoaded, !isLoading, !isFinished, !isPaging else { return }
    isPaging = true
    defer { isPaging = false }
    await feed.loadMore(shelf)
    apply(feed.snapshot(shelf))
  }

  /// 切换分栏。同步清空列表，让新分栏先回到骨架态。
  func setShelf(_ next: FeedShelf) {
    guard next != shelf else { return }
    shelf = next
    items = []
    errorMessage = nil
    isFinished = false
    isLoading = false
    hasLoaded = false
  }

  // MARK: - 卡片动作

  /// 这张卡片能否点进详情。原始 URI 卡片的 `bvid` 不是 BV 号，返回 nil 让视图传 `onTap: nil`。
  func select(_ item: VideoCardModel) -> Route? {
    guard VideoCardMapper.opensVideoDetail(bvid: item.bvid) else { return nil }
    return .video(bvid: item.bvid, cid: item.cid)
  }

  func watchLater(_ item: VideoCardModel) async {
    do {
      try await actions.addToWatchLater(bvid: item.bvid, aid: item.aid)
    } catch {
      actionError = error.localizedDescription
    }
  }

  func dislike(_ item: VideoCardModel) async {
    do {
      let submitted = try await actions.dislike(bvid: item.bvid)
      if submitted {
        apply(feed.snapshot(shelf))
      } else {
        actionError = "暂时无法标记为不感兴趣"
      }
    } catch {
      actionError = error.localizedDescription
    }
  }

  func share(_ item: VideoCardModel) {
    guard VideoCardMapper.opensVideoDetail(bvid: item.bvid),
      let url = URL(string: "https://www.bilibili.com/video/" + item.bvid)
    else { return }
    shareItem = HomeShareItem(url: url)
  }

  func clearActionError() { actionError = nil }
  func clearShareItem() { shareItem = nil }

  /// 长按菜单。收藏留到阶段 3，本阶段不出现。
  ///
  /// 标题走 `String(localized:)`：`VideoCardMenuAction.title` 是 `String`，
  /// 直接传字面量不会查 String Catalog。
  func menuActions(for item: VideoCardModel) -> [VideoCardMenuAction] {
    var list: [VideoCardMenuAction] = []
    if VideoCardMapper.opensVideoDetail(bvid: item.bvid) {
      list.append(
        VideoCardMenuAction(
          id: "watch-later", title: String(localized: "稍后再看"), systemImage: "clock"
        ) {
          Task { await self.watchLater(item) }
        })
      list.append(
        VideoCardMenuAction(
          id: "share", title: String(localized: "分享"), systemImage: "square.and.arrow.up"
        ) {
          self.share(item)
        })
    }
    list.append(
      VideoCardMenuAction(
        id: "not-interested", title: String(localized: "不感兴趣"), systemImage: "hand.thumbsdown",
        isDestructive: true
      ) {
        Task { await self.dislike(item) }
      })
    return list
  }

  // MARK: - 私有

  private func apply(_ snapshot: FeedSnapshot) {
    items = snapshot.items
    isLoading = snapshot.isLoading
    isFinished = snapshot.isFinished
    errorMessage = snapshot.errorMessage
    hasLoaded = true
  }
}

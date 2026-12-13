import AliothDesignSystem
import Foundation

/// 契约 `FeedService` 的内核适配：内部只包一层 `FeedModel`，
/// 分页游标、去重、推荐规则过滤、挂起页合并全部留在内核。
@MainActor
final class FeedServiceAdapter: FeedService {
  /// 与 `VideoActionAdapter` 共用同一个实例（负反馈要按 bvid 回查内核 `Video`）。
  let model: FeedModel

  init(model: FeedModel = FeedModel()) {
    self.model = model
  }

  /// 真实屏幕像素（短边 / 长边）。内核默认 `(1080, 2400)`，必须由 App 层按
  /// 实际屏幕设置；**不读 `UIScreen.main.bounds`**，由首页用 `GeometryReader` +
  /// `displayScale` 推算后调用。
  func updateScreenEdges(short: Int, long: Int) {
    guard short > 0, long > 0 else { return }
    model.screenEdges = (short: min(short, long), long: max(short, long))
  }

  func refresh(_ shelf: FeedShelf) async {
    await model.load(Self.shelf(shelf), reset: true)
  }

  func loadMore(_ shelf: FeedShelf) async {
    // 内核 `load(reset:false)` 在 `busy || finished || held != nil` 时**静默 return**，
    // 并且新页回来时若 `moving && !nearBottom` 会被挂起；不置位翻页就永远失败。
    model.nearBottom = true
    if model.moving { model.moving = false }
    await model.load(Self.shelf(shelf), reset: false)
    model.nearBottom = false
  }

  func snapshot(_ shelf: FeedShelf) -> FeedSnapshot {
    FeedSnapshot(
      items: model.videos.map(VideoCardMapper.map),
      isLoading: model.busy,
      isFinished: model.finished,
      errorMessage: model.error
    )
  }

  private static func shelf(_ shelf: FeedShelf) -> Shelf {
    switch shelf {
    case .recommended: return .recommended
    case .popular: return .popular
    }
  }
}

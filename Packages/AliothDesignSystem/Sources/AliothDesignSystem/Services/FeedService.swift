import Foundation

/// 首页等列表用的信息流分栏。
public enum FeedShelf: String, CaseIterable, Sendable, Hashable {
  case recommended
  case popular
}

/// 一次读取的信息流快照。ViewModel 每次调用服务后读它来更新自己的 `@Observable` 状态。
public struct FeedSnapshot: Sendable, Equatable {
  public var items: [VideoCardModel]
  public var isLoading: Bool
  /// 已到末页；为 true 时再触发 `loadMore` 会被服务静默丢弃。
  public var isFinished: Bool
  public var errorMessage: String?

  public init(
    items: [VideoCardModel] = [],
    isLoading: Bool = false,
    isFinished: Bool = false,
    errorMessage: String? = nil
  ) {
    self.items = items
    self.isLoading = isLoading
    self.isFinished = isFinished
    self.errorMessage = errorMessage
  }

  public static let empty = FeedSnapshot()
}

/// 信息流数据源。
///
/// 实现方（App 适配层）内部包内核 `FeedModel`：分页游标、去重、推荐规则过滤、
/// 挂起页合并都留在内核，**不要**在适配层另造一套分页。
/// 已知坑：内核 `load(reset:false)` 在 `busy/finished/有挂起页` 时会直接 return，
/// 适配层必须在 `loadMore` 里先把 `nearBottom`/`moving` 置位，否则翻页会静默失败。
@MainActor
public protocol FeedService: AnyObject {
  /// 重新拉第一页（对应下拉刷新）。
  func refresh(_ shelf: FeedShelf) async
  /// 追加下一页（对应滚动到底）。
  func loadMore(_ shelf: FeedShelf) async
  /// 当前快照。
  func snapshot(_ shelf: FeedShelf) -> FeedSnapshot
}

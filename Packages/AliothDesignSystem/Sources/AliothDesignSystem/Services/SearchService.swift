import Foundation

/// 搜索页数据源。
///
/// 实现方（App 适配层）包内核 `BiliAPI` 的搜索入口与 `SearchHistoryStore`：
/// 分页游标、风控识别、推荐规则过滤、历史写队列都留在内核，
/// **不要**在适配层另造一套分页或直接写 `UserDefaults`。
///
/// 账号口径：搜索四个入口都走内核 `.recommend` 角色，游客同样可用；
/// 只有服务端 `v_voucher` 风控需要去网页验证。
@MainActor
public protocol SearchService: AnyObject {
  /// 默认搜索词（空态第一块）。没有或失败时返回 nil，界面不显示这一块。
  func defaultWord() async -> String?

  /// 热搜榜。失败返回空数组，不阻塞空态其余内容。
  func trends(limit: Int) async -> [SearchTrend]

  /// 输入建议词。调用方负责 300ms 防抖与取消；这里不做节流。
  func suggestions(_ term: String) async -> [String]

  /// 分页搜索。`page` 从 1 开始。
  ///
  /// `filters` 只对综合 / 视频域生效；其它域由适配层丢弃，不把
  /// 视频筛选键混进用户 / 专栏搜索。
  func search(
    term: String, scope: SearchScope, page: Int, filters: SearchFilters
  ) async throws -> SearchPage

  /// 搜索历史（内核已去重，最多 20 条）。
  func history() async -> [String]

  /// 写搜索历史。`failure` 在写入失败时回主线程，调用方自行提示。
  func writeHistory(
    _ change: SearchHistoryChange, failure: @escaping @MainActor (String) -> Void)
}

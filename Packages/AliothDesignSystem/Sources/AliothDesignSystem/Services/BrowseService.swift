import Foundation

/// 分区 / 番剧索引的数据源。
///
/// 实现方（App 适配层）内部包内核 `BiliAPI`：
/// - 分区榜：`/x/web-interface/ranking/v2`（`rid` = 分区 id）；
/// - 番剧 / 影视索引：`/pgc/season/index/result`（`category` 即 `season_type`）。
///
/// 视图层只认设计系统模型，内核 `Video` / `Season` 不越过适配层。
@MainActor
public protocol BrowseService: AnyObject {
  /// 某个分区的排行榜（服务端排序，单页）。
  ///
  /// - Parameter partition: 分区 id；`0` 表示全站。账号口径由适配层决定
  ///   （`.role(.recommend)`，游客传空串）。
  func ranking(partition: Int64) async throws -> [VideoCardModel]

  /// 番剧 / 影视分类索引的一页（每页 20 条，页码从 1 开始）。
  ///
  /// - Parameters:
  ///   - category: `season_type`：1 番剧、4 国创、2 电影、5 剧集、7 综艺、3 纪录片。
  ///   - page: 页码，从 1 开始。
  ///   - order: 内核透传的排序字段（`0` 为默认排序）。
  func seasons(category: Int, page: Int, order: Int) async throws -> SeasonPage
}

public extension BrowseService {
  /// 默认排序的便捷重载。
  func seasons(category: Int, page: Int) async throws -> SeasonPage {
    try await seasons(category: category, page: page, order: 0)
  }
}

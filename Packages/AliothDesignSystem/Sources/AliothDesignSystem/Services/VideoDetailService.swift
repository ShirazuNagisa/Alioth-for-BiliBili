import Foundation

/// 视频详情与互动服务。实现方包内核 `BiliAPI.detail` / `EngagementAPI` /
/// `RelationAPI` / `RankingsAPI.related` / `videoTags`。
///
/// 账号口径：内核 `detail()` 走 `.heartbeat`，互动与关注走 `.main`；
/// 实现方统一用主账号做互动与关注（单账号场景无差异）。
@MainActor
public protocol VideoDetailService: AnyObject {
  func detail(bvid: String) async throws -> VideoDetailModel
  func engagement(bvid: String) async throws -> EngagementState

  func setLike(bvid: String, aid: Int64?, on: Bool) async throws
  /// 投币。`count` 取 1 或 2；内核会校验上限。
  func addCoins(bvid: String, aid: Int64?, count: Int, withLike: Bool) async throws
  func setWatchLater(bvid: String, aid: Int64?, add: Bool) async throws
  func setFollow(mid: Int64, following: Bool) async throws

  /// 取收藏夹列表（含该稿件已在哪些夹里），供选夹界面用。
  func favoriteFolders(bvid: String) async throws -> [FavoriteFolderModel]
  /// 批量增删收藏夹。
  func setFavorite(bvid: String, aid: Int64?, add: [Int64], remove: [Int64]) async throws
}

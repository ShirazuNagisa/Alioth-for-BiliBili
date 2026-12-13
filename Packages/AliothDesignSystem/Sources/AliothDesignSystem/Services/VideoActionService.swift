import Foundation

/// 视频卡片上的互动动作。
///
/// 与 `FeedService` 分开：信息流只负责取数，动作走这里。
/// 收藏（需要先选收藏夹）与点赞 / 投币在详情页阶段接入同一套服务。
@MainActor
public protocol VideoActionService: AnyObject {
  /// 加入稍后再看。未登录会抛错，由调用方引导登录。
  func addToWatchLater(bvid: String, aid: Int64?) async throws
  /// 从稍后再看移除。
  func removeFromWatchLater(bvid: String, aid: Int64?) async throws
  /// 负反馈（不感兴趣）。
  ///
  /// 返回是否真的提交成功：内核的负反馈**只对移动端推荐流卡片有效**，
  /// 其它来源会抛「推荐卡片已变更」，适配层应把它转成 `false` 而不是错误。
  func dislike(bvid: String) async throws -> Bool
}

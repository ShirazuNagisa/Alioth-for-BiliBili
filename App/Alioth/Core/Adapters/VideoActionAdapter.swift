import AliothDesignSystem
import Foundation

/// 契约 `VideoActionService` 的内核适配。
///
/// 未登录一律让错误抛出（调用方用 alert 呈现），不静默成功。
@MainActor
final class VideoActionAdapter: VideoActionService {
  /// 与 `FeedServiceAdapter` 共用：负反馈要按 bvid 回查内核 `Video`，成功后从列表移除。
  private let feed: FeedModel

  init(feed: FeedModel) {
    self.feed = feed
  }

  func addToWatchLater(bvid: String, aid: Int64?) async throws {
    try await later(bvid: bvid, aid: aid, removing: false)
  }

  func removeFromWatchLater(bvid: String, aid: Int64?) async throws {
    try await later(bvid: bvid, aid: aid, removing: true)
  }

  /// 负反馈。内核的推荐负反馈**只对移动端推荐流卡片有效**，
  /// 其它来源会抛「推荐卡片已变更」，这里转成 `false` 而不是错误。
  @discardableResult
  func dislike(bvid: String) async throws -> Bool {
    guard let video = feed.videos.first(where: { $0.bvid == bvid }) else { return false }

    var submitted = false
    // 推荐流卡片：优先走移动端负反馈（group / reason 取三点菜单第一项）。
    if let menu = video.recommendMenu?.first, let reason = menu.reasons?.first?.id,
      let recommendOwner = try await ownerID(for: .recommend)
    {
      do {
        try await BiliAPI.shared.feedFeedback(
          video, group: menu.type, reason: reason, undo: false, uid: recommendOwner)
        submitted = true
      } catch {
        // 推荐卡片已变更 / 未完成移动端授权：回退到稿件级负反馈。
      }
    }

    if !submitted {
      guard let aid = video.aid ?? ArchiveNumber.av(video.bvid), aid > 0 else { return false }
      let mainOwner = try await requireOwnerID(for: .main)
      do {
        try await BiliAPI.shared.archiveDislike(aid, undo: false, owner: mainOwner)
      } catch let error as ServiceError where error.message.contains("推荐卡片已变更") {
        return false
      }
    }

    feed.remove(where: { $0.bvid == bvid })
    return true
  }

  // MARK: - 私有

  private func later(bvid: String, aid: Int64?, removing: Bool) async throws {
    let owner = try await requireOwnerID(for: .main)
    let request = try PlaybackSocialRequest.later(
      EngagementItem(bvid: bvid, aid: aid, episode: nil, copyright: nil), removing: removing)
    try await BiliAPI.shared.submit(request.path, request.fields, expectedAccount: owner)
  }

  /// 指定角色当前绑定的账号 uid（没有就是 nil）。
  /// `submit` / `sendPreference` 会用 `expectedAccount` 校对，传错会抛「账号已切换」，
  /// 所以按接口实际使用的角色取 owner。
  private func ownerID(for role: AccountRole) async throws -> String? {
    try await AccountJar.shared.state().owner(.role(role)).flatMap { $0.isEmpty ? nil : $0 }
  }

  private func requireOwnerID(for role: AccountRole) async throws -> String {
    guard let id = try await ownerID(for: role) else { throw ServiceError(String(localized: "请先登录")) }
    return id
  }
}

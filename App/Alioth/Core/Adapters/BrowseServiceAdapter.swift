import AliothDesignSystem
import Foundation

/// 番剧 / 影视详情的一次读取结果。
///
/// 展示模型（`SeasonDetailModel`）给视图用；`episodes` 是内核条目，只用于
/// `EpisodePlayerView` 取流——内核 `SeasonInfo.Episode` 不出现在设计系统契约里。
///
/// 同时带有内核选集，因此这里标 `@unchecked Sendable`：结构体不可变，
/// 内核条目是纯值类型，只会在主线程内被读取。
struct SeasonPlaybackSnapshot: @unchecked Sendable {
  var detail: SeasonDetailModel
  /// 可播放的 `ep_id` → 内核条目。
  let episodes: [Int64: SeasonInfo.Episode]
  /// 内核 `season_type`（1 番剧、4 国创、2 电影……），取流与历史记录需要。
  let seasonType: Int?
}

/// 番剧 / 影视详情页的数据源（App 层协议）。
///
/// 比设计系统的 `BrowseService` 多带内核选集与追番写操作；同样由
/// `BrowseServiceAdapter` 实现，`#Preview` 用 mock 实现。
@MainActor
protocol SeasonDetailProviding: AnyObject {
  /// 读取详情（游客可用；未登录时 `isFollowed` 为 nil）。
  func seasonSnapshot(id: Int64) async throws -> SeasonPlaybackSnapshot
  /// 追番 / 取消追番。未登录抛「请先登录」。
  func setFollow(seasonID: Int64, following: Bool) async throws
  /// 某些集的 `cid` 为 0，但内核允许用 aid/bvid 补；播放前必须补一次。
  func resolveEpisode(_ episode: SeasonInfo.Episode) async throws -> SeasonInfo.Episode
}

/// 契约 `BrowseService` 与 `SeasonDetailProviding` 的内核适配。
///
/// 账号口径：
/// - 分区榜走 `.role(.recommend)`，游客传空串（与首页推荐一致）；
/// - 番剧索引 `/pgc/season/index/result` 内核不带身份，游客可用；
/// - 详情 `/pgc/view/web/season` 路由到 `.heartbeat`，`expectedAccount` 必须用该角色 owner；
/// - 追番状态 / 写操作走主账号（`/pgc/web/follow/*` 不在路由表，默认 `.role(.main)`）。
@MainActor
final class BrowseServiceAdapter: BrowseService, SeasonDetailProviding {
  // MARK: - 分区

  func ranking(partition: Int64) async throws -> [VideoCardModel] {
    let owner = await owner(.recommend) ?? ""
    return try await BiliAPI.shared.browseRanking(rid: partition, owner: owner)
  }

  // MARK: - 番剧 / 影视索引

  func seasons(category: Int, page: Int, order: Int) async throws -> SeasonPage {
    try await BiliAPI.shared.browseSeasons(category: category, page: page, order: order)
  }

  // MARK: - 详情 / 追番

  func seasonSnapshot(id: Int64) async throws -> SeasonPlaybackSnapshot {
    let viewer = await owner(.heartbeat)
    let followOwner = await owner(.main)
    return try await BiliAPI.shared.seasonPlaybackSnapshot(
      id: id, viewer: viewer, followOwner: followOwner)
  }

  func setFollow(seasonID: Int64, following: Bool) async throws {
    guard let followOwner = await owner(.main) else {
      throw ServiceError("请先登录")
    }
    try await BiliAPI.shared.setSeasonFollow(
      seasonID: seasonID, status: following ? -1 : 0, owner: followOwner)
  }

  func resolveEpisode(_ episode: SeasonInfo.Episode) async throws -> SeasonInfo.Episode {
    guard episode.cid == 0, episode.canResolveCID else { return episode }
    let history = await owner(.heartbeat) ?? ""
    return try await BiliAPI.shared.catalogEpisode(episode, history: history)
  }

  // MARK: - 私有

  private func owner(_ role: AccountRole) async -> String? {
    (try? await AccountJar.shared.state())?.owner(.role(role))
  }
}

// MARK: - 内核映射

// 映射全部在 `BiliAPI` 的 actor 隔离内完成：内核 `Video` / `Season` / `SeasonInfo`
// 不直接跨 actor 带回主线程（与 `VideoDetailServiceAdapter` 同一套做法）。
extension BiliAPI {
  fileprivate func browseRanking(rid: Int64, owner: String) async throws -> [VideoCardModel] {
    let videos = try await ranking(rid: rid, owner: owner)
    return videos.map(VideoCardMapper.map)
  }

  fileprivate func browseSeasons(category: Int, page: Int, order: Int) async throws -> SeasonPage {
    let result = try await seasons(category, page: page, order: order)
    return SeasonPage(
      items: result.items.map(BrowseMapper.seasonCard),
      nextPage: result.next.flatMap(Int.init))
  }

  fileprivate func seasonPlaybackSnapshot(
    id: Int64, viewer: String?, followOwner: String?
  ) async throws -> SeasonPlaybackSnapshot {
    // `seasonInfo` 游客可用；登录后按 `.heartbeat` 角色校验身份。
    let info = try await seasonInfo(id, expectedAccount: viewer)

    // 登录后追番状态以 `/season/user/status` 为准；失败就退回详情里的 `user_status`。
    var followed = info.user_status?.favored.map { $0 != 0 }
    if let followOwner,
      let status = try? await seasonFollowStatus(seasonID: id, owner: followOwner)
    {
      followed = (status.follow ?? status.followStatus ?? 0) != 0
    }

    let detail = BrowseMapper.seasonDetail(info, requestedID: id, isFollowed: followed)

    // 只放可播条目：灰色不可播的集不需要拿给播放器。
    var episodes = [Int64: SeasonInfo.Episode]()
    for group in info.groups {
      for episode in group.episodes where episode.catalogPlayable {
        episodes[episode.id] = episode
      }
    }

    return SeasonPlaybackSnapshot(
      detail: detail, episodes: episodes, seasonType: info.type)
  }
}

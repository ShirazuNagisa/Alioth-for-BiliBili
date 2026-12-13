import AliothDesignSystem
import Foundation

/// 详情页一次读取的内核快照。
///
/// 只装 Sendable 的契约模型，跨 actor 边界安全；内核 `Video` / `Folder` /
/// `VideoEngagement` 一律在 `BiliAPI` 的 actor 隔离内完成映射。
struct VideoDetailSnapshot: Sendable {
  let detail: VideoDetailModel
  let engagement: EngagementState
}

/// 契约 `VideoDetailService` 的内核适配。
///
/// 账号口径：详情走内核 `.heartbeat`；互动 / 关注 / 收藏统一用主账号。
/// 游客只读详情与相关推荐，互动读取回空状态，写操作抛「请先登录」。
@MainActor
final class VideoDetailServiceAdapter: VideoDetailService {
  /// 最近一次读取的详情：写操作需要 `aid` / `copyright`，契约接口只给 bvid。
  private var cachedDetail: VideoDetailModel?
  /// `detail()` 已经并发取过互动状态，紧随其后的 `engagement()` 直接复用，少一次请求。
  private var cachedEngagement: EngagementState?
  private var cachedEngagementBVID: String?

  // MARK: - 读

  func detail(bvid: String) async throws -> VideoDetailModel {
    let owner = try? await AccountJar.shared.current(.role(.main))?.id
    let snapshot = try await BiliAPI.shared.videoDetailSnapshot(
      bvid: bvid, owner: owner ?? "", signedIn: owner != nil)
    cachedDetail = snapshot.detail
    cachedEngagement = snapshot.engagement
    cachedEngagementBVID = snapshot.detail.bvid
    return snapshot.detail
  }

  func engagement(bvid: String) async throws -> EngagementState {
    if cachedEngagementBVID == bvid, let cachedEngagement { return cachedEngagement }
    guard let owner = try? await AccountJar.shared.current(.role(.main))?.id else {
      // 游客没有互动状态；回空状态而不是抛错，操作栏照常展示（点击时引导登录）。
      return EngagementState()
    }
    return try await BiliAPI.shared.engagementState(bvid: bvid, owner: owner)
  }

  // MARK: - 写

  func setLike(bvid: String, aid: Int64?, on: Bool) async throws {
    let owner = try await requireOwner()
    let request = try PlaybackSocialRequest.like(item(bvid: bvid, aid: aid), on: on)
    try await BiliAPI.shared.submit(request.path, request.fields, expectedAccount: owner)
  }

  func addCoins(bvid: String, aid: Int64?, count: Int, withLike: Bool) async throws {
    let owner = try await requireOwner()
    // 内核只接受「本次投几枚」，上限判断需要当前已投数，先读一次真实值。
    let already = try await BiliAPI.shared.coinedCoins(bvid: bvid, owner: owner)
    let request = try PlaybackSocialRequest.coin(
      item(bvid: bvid, aid: aid), amount: count, already: already, withLike: withLike)
    try await BiliAPI.shared.submit(request.path, request.fields, expectedAccount: owner)
  }

  func setWatchLater(bvid: String, aid: Int64?, add: Bool) async throws {
    let owner = try await requireOwner()
    let request = try PlaybackSocialRequest.later(
      item(bvid: bvid, aid: aid), removing: !add)
    try await BiliAPI.shared.submit(request.path, request.fields, expectedAccount: owner)
  }

  func setFollow(mid: Int64, following: Bool) async throws {
    guard mid > 0 else { throw ServiceError(String(localized: "无法关注该 UP 主")) }
    let owner = try await requireOwner()
    try await BiliAPI.shared.setFollow(mid, following: following, owner: owner)
  }

  func favoriteFolders(bvid: String) async throws -> [FavoriteFolderModel] {
    let owner = try await requireOwner()
    let videoID = cachedDetail?.bvid == bvid ? cachedDetail?.aid : nil
    return try await BiliAPI.shared.favoriteFolders(
      owner: owner, videoID: videoID ?? ArchiveNumber.av(bvid))
  }

  func setFavorite(bvid: String, aid: Int64?, add: [Int64], remove: [Int64]) async throws {
    guard !add.isEmpty || !remove.isEmpty else { return }
    let owner = try await requireOwner()
    try await BiliAPI.shared.favorite(
      item(bvid: bvid, aid: aid), add: add, remove: remove, owner: owner)
  }

  // MARK: - 私有

  /// 写操作需要的内核 `EngagementItem`。
  ///
  /// `copyright` 决定投币上限（转载 1 枚 / 自制 2 枚），只能用详情缓存；
  /// 编号非法时由 `PlaybackSocialRequest` 自己抛错。
  private func item(bvid: String, aid: Int64?) -> EngagementItem {
    let detail = cachedDetail?.bvid == bvid ? cachedDetail : nil
    return EngagementItem(
      bvid: bvid, aid: aid ?? detail?.aid, episode: nil, copyright: detail?.copyright)
  }

  private func requireOwner() async throws -> String {
    guard let id = try await AccountJar.shared.current(.role(.main))?.id else {
      throw ServiceError(String(localized: "请先登录"))
    }
    return id
  }
}

// MARK: - 内核映射

// 所有映射都在 `BiliAPI` 的 actor 隔离内完成：`Video` / `VideoTag` / `Folder` /
// `VideoEngagement` 不是 Sendable，直接把内核结果带出 actor 会触发并发警告
// （与 `CommentServiceAdapter` 同一套做法）。
//
// 每个可选块单独 `try?`：失败只丢该块，只有详情本身失败才向上抛。
extension BiliAPI {
  fileprivate func videoDetailSnapshot(
    bvid: String, owner: String, signedIn: Bool
  ) async throws -> VideoDetailSnapshot {
    let video = try await detail(bvid)
    let mid = video.owner?.mid
    let cid = video.cid ?? video.pages?.first?.cid

    // 详情拿到 owner / cid 后才能拼其余请求，所以其余五块彼此并发。
    async let engagementValue = engagementIfSignedIn(
      bvid: bvid, owner: owner, signedIn: signedIn)
    async let relatedValue = relatedOrEmpty(bvid: bvid, owner: owner)
    async let tagsValue = tagsIfPresent(bvid: bvid, cid: cid, owner: owner)
    async let relationValue = relationIfSignedIn(mid: mid, owner: owner, signedIn: signedIn)
    async let statsValue = stats(mid: mid, owner: owner)

    let (engagement, related, tags, relation, stats) =
      await (engagementValue, relatedValue, tagsValue, relationValue, statsValue)

    let selfBVID = video.bvid
    let detail = VideoDetailModel(
      bvid: video.bvid,
      aid: video.aid,
      cid: video.cid,
      title: video.title,
      descriptionText: video.desc ?? "",
      coverURL: httpsURL(video.pic),
      duration: video.duration.map(TimeInterval.init),
      publishedAt: video.pubdate.flatMap {
        $0 > 0 ? Date(timeIntervalSince1970: TimeInterval($0)) : nil
      },
      views: video.stat?.view,
      danmakuCount: video.stat?.danmaku,
      likeCount: video.stat?.like,
      coinCount: video.stat?.coin,
      favoriteCount: video.stat?.favorite,
      shareCount: video.stat?.share,
      author: video.owner.map { owner in
        CreatorSummary(
          mid: owner.mid ?? 0,
          name: owner.name ?? "",
          avatarURL: owner.avatar,
          followerCount: stats?.follower.map { Int(clamping: $0) })
      },
      tags: tags.map(\.tag_name),
      pages: (video.pages ?? []).map { part in
        VideoPageModel(
          id: part.cid,
          index: part.page,
          title: part.part,
          duration: part.duration.map(TimeInterval.init))
      },
      // 相关推荐里偶尔混进自己，列表里没有意义。
      related: related.map(VideoCardMapper.map).filter { $0.bvid != selfBVID },
      // 关注状态只认 `relation`，不拿 `Video.is_followed` 冒充。
      isFollowed: relation?.followed,
      copyright: video.copyright
    )

    return VideoDetailSnapshot(
      detail: detail,
      engagement: engagement.map {
        EngagementState(
          isLiked: $0.liked,
          isCoined: $0.coins > 0,
          coinedCount: $0.coins,
          isFavorited: $0.starred)
      } ?? EngagementState()
    )
  }

  fileprivate func engagementState(bvid: String, owner: String) async throws -> EngagementState {
    let value = try await engagement(bvid: bvid, owner: owner)
    return EngagementState(
      isLiked: value.liked,
      isCoined: value.coins > 0,
      coinedCount: value.coins,
      isFavorited: value.starred)
  }

  fileprivate func coinedCoins(bvid: String, owner: String) async throws -> Int {
    try await engagement(bvid: bvid, owner: owner).coins
  }

  fileprivate func favoriteFolders(owner: String, videoID: Int64?) async throws
    -> [FavoriteFolderModel]
  {
    let rows = try await folders(
      uid: owner, videoID: videoID, resourceType: 2, expectedAccount: owner)
    return rows.map {
      FavoriteFolderModel(
        id: $0.id,
        title: $0.title,
        mediaCount: $0.media_count,
        isDefault: $0.isDefault,
        containsVideo: $0.fav_state == 1)
    }
  }

  // MARK: - 并发块

  private func engagementIfSignedIn(
    bvid: String, owner: String, signedIn: Bool
  ) async -> VideoEngagement? {
    guard signedIn else { return nil }
    return try? await engagement(bvid: bvid, owner: owner)
  }

  private func relatedOrEmpty(bvid: String, owner: String) async -> [Video] {
    (try? await related(bvid: bvid, owner: owner)) ?? []
  }

  private func tagsIfPresent(bvid: String, cid: Int64?, owner: String) async -> [VideoTag] {
    guard let cid else { return [] }
    return (try? await videoTags(bvid: bvid, cid: cid, owner: owner)) ?? []
  }

  private func relationIfSignedIn(
    mid: Int64?, owner: String, signedIn: Bool
  ) async -> CreatorRelation? {
    guard signedIn, let mid, mid > 0 else { return nil }
    return try? await relation(fid: mid, owner: owner)
  }

  /// 粉丝数是公开数据，游客也能读（`expectedAccount` 传空串表示不校验身份）。
  private func stats(mid: Int64?, owner: String) async -> RelationStats? {
    guard let mid, mid > 0 else { return nil }
    return try? await relationStats(vmid: mid, owner: owner)
  }
}

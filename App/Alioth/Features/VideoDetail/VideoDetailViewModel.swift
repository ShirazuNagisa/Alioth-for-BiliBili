import AliothDesignSystem
import Foundation
import Observation

/// 视频详情页状态机。
///
/// 只依赖契约 `VideoDetailService`，所以 `#Preview` 可以用 mock 完全脱离内核。
/// 所有写操作都是「先乐观更新、失败整体回滚到操作前快照」，
/// 失败原因统一进 `actionError`，由页面与收藏夹 sheet 各自呈现。
@MainActor
@Observable
final class VideoDetailViewModel {
  @ObservationIgnored private let service: any VideoDetailService
  /// 路由带进来的 cid（列表卡片点进来的那个分 P）。
  @ObservationIgnored private let routeCID: Int64?
  let bvid: String

  private(set) var detail: VideoDetailModel?
  private(set) var engagement = EngagementState()
  private(set) var isFollowed = false
  /// 粉丝数；来源没给就保持 nil，不在本地编造。
  private(set) var followerCount: Int?
  private(set) var isLoading = false
  /// 页面级错误（详情加载失败）；互动读取失败不写这里。
  private(set) var errorMessage: String?
  /// 写操作 / 收藏夹读取失败的原因，供 `.alert` 展示。
  var actionError: String?

  /// 当前分 P；默认取路由 cid → 详情 cid → 第一个分 P。
  private(set) var currentPage: VideoPageModel?
  private(set) var folders: [FavoriteFolderModel] = []
  private(set) var isLoadingFolders = false

  private var hasLoaded = false
  /// 同一时刻每种写操作只允许一个请求，保证回滚落在原状态上。
  private var running: Set<Action> = []

  private enum Action: Hashable {
    case like
    case coin
    case follow
    case favorite
  }

  init(bvid: String, cid: Int64?, service: any VideoDetailService) {
    self.bvid = bvid
    self.routeCID = cid
    self.service = service
  }

  // MARK: - 加载

  /// 首次加载（已加载过就不重复拉）。
  func load() async {
    guard !hasLoaded, !isLoading else { return }
    isLoading = true
    await fetch()
    isLoading = false
  }

  /// 下拉刷新 / 错误重试 / 登录后刷新互动态。
  ///
  /// 已有内容时不铺骨架，静默刷新避免页面闪一下。
  func refresh() async {
    guard !isLoading else { return }
    if detail == nil { isLoading = true }
    await fetch()
    isLoading = false
  }

  /// 切换分 P。播放器自己监听请求值变化换片。
  func select(page: VideoPageModel) {
    guard page.id != currentPage?.id else { return }
    currentPage = page
  }

  // MARK: - 写操作

  /// 点赞 / 取消点赞。
  func setLike(_ on: Bool) async {
    guard let detail, engagement.isLiked != on, !running.contains(.like) else { return }
    let previousDetail = detail
    let previousEngagement = engagement

    running.insert(.like)
    defer { running.remove(.like) }

    engagement.isLiked = on
    self.detail = detail.withLikeCount(detail.likeCount.map { max(0, $0 + (on ? 1 : -1)) })

    do {
      try await service.setLike(bvid: bvid, aid: detail.aid, on: on)
    } catch {
      self.detail = previousDetail
      engagement = previousEngagement
      actionError = error.localizedDescription
    }
  }

  /// 投币。`count` 是本次投的枚数，超过剩余额度时自动收窄。
  func addCoins(_ count: Int) async {
    guard let detail, count > 0, !running.contains(.coin) else { return }
    let already = engagement.coinedCount ?? (engagement.isCoined ? 1 : 0)
    let remaining = detail.maxCoins - already
    guard remaining > 0 else { return }
    let amount = min(count, remaining)

    let previousDetail = detail
    let previousEngagement = engagement

    running.insert(.coin)
    defer { running.remove(.coin) }

    engagement.isCoined = true
    engagement.coinedCount = already + amount
    self.detail = detail.withCoinCount(detail.coinCount.map { $0 + amount })

    do {
      try await service.addCoins(
        bvid: bvid, aid: detail.aid, count: amount, withLike: false)
    } catch {
      self.detail = previousDetail
      engagement = previousEngagement
      actionError = error.localizedDescription
    }
  }

  /// 关注 / 取关。粉丝数只做 ±1 的本地修正，不编造绝对值。
  func toggleFollow() async {
    guard let author = detail?.author, author.mid > 0, !running.contains(.follow) else { return }
    let next = !isFollowed
    let previousFollowed = isFollowed
    let previousCount = followerCount

    running.insert(.follow)
    defer { running.remove(.follow) }

    isFollowed = next
    followerCount = followerCount.map { max(0, $0 + (next ? 1 : -1)) }

    do {
      try await service.setFollow(mid: author.mid, following: next)
    } catch {
      isFollowed = previousFollowed
      followerCount = previousCount
      actionError = error.localizedDescription
    }
  }

  // MARK: - 收藏

  /// 读取收藏夹（含该稿件当前在哪些夹里）。
  func loadFolders() async {
    guard !isLoadingFolders else { return }
    isLoadingFolders = true
    defer { isLoadingFolders = false }

    do {
      folders = try await service.favoriteFolders(bvid: bvid)
    } catch {
      actionError = error.localizedDescription
    }
  }

  /// 按收藏夹 sheet 的原状态差集提交增删。
  ///
  /// - Returns: 成功（含无改动）为 `true`，失败为 `false`，sheet 据此决定是否收起。
  @discardableResult
  func applyFavorite(add: [Int64], remove: [Int64]) async -> Bool {
    guard !add.isEmpty || !remove.isEmpty else { return true }
    guard let detail, !running.contains(.favorite) else { return false }

    let previousDetail = detail
    let previousEngagement = engagement
    let previousFolders = folders

    running.insert(.favorite)
    defer { running.remove(.favorite) }

    var contained = Set(folders.lazy.filter(\.containsVideo).map(\.id))
    add.forEach { contained.insert($0) }
    remove.forEach { contained.remove($0) }

    folders = folders.map { $0.withContainsVideo(contained.contains($0.id)) }
    engagement.isFavorited = !contained.isEmpty
    if previousEngagement.isFavorited != engagement.isFavorited {
      self.detail = detail.withFavoriteCount(
        detail.favoriteCount.map { max(0, $0 + (engagement.isFavorited ? 1 : -1)) })
    }

    do {
      try await service.setFavorite(bvid: bvid, aid: detail.aid, add: add, remove: remove)
      return true
    } catch {
      self.detail = previousDetail
      engagement = previousEngagement
      folders = previousFolders
      actionError = error.localizedDescription
      return false
    }
  }

  func clearActionError() { actionError = nil }

  // MARK: - 私有

  private func fetch() async {
    do {
      let next = try await service.detail(bvid: bvid)
      detail = next
      errorMessage = nil
      hasLoaded = true
      followerCount = next.author?.followerCount
      isFollowed = next.isFollowed ?? false
      applyCurrentPage(for: next)
      await refreshEngagement()
    } catch {
      errorMessage = error.localizedDescription
      if detail == nil { hasLoaded = false }
    }
  }

  private func refreshEngagement() async {
    do {
      engagement = try await service.engagement(bvid: bvid)
    } catch {
      // 互动读取失败不是页面级失败：保留上一次状态，不打扰用户。
      // 适配层已把「游客」映射成空状态，所以退出登录时这里也会归零。
    }
  }

  /// 分 P 选择：优先保留当前选择，其次路由 cid，最后详情 cid。
  private func applyCurrentPage(for detail: VideoDetailModel) {
    let candidates = [currentPage?.id, routeCID, detail.cid].compactMap { $0 }

    if let matched = candidates.first(where: { id in
      detail.pages.contains { $0.id == id }
    }), let page = detail.pages.first(where: { $0.id == matched }) {
      currentPage = page
      return
    }

    if let page = detail.pages.first {
      currentPage = page
      return
    }

    // 没有分 P 列表但详情给了 cid：合成单 P 条目，播放器才能起播。
    if let cid = candidates.first {
      currentPage = VideoPageModel(
        id: cid, index: 1, title: detail.title, duration: detail.duration)
    } else {
      currentPage = nil
    }
  }
}

// MARK: - 契约模型的只读副本

// `VideoDetailModel` / `FavoriteFolderModel` 全是 `let`，本地更新计数只能整体重建。
private extension VideoDetailModel {
  func replacingCounts(like: Int?, coin: Int?, favorite: Int?) -> VideoDetailModel {
    VideoDetailModel(
      bvid: bvid,
      aid: aid,
      cid: cid,
      title: title,
      descriptionText: descriptionText,
      coverURL: coverURL,
      duration: duration,
      publishedAt: publishedAt,
      views: views,
      danmakuCount: danmakuCount,
      likeCount: like,
      coinCount: coin,
      favoriteCount: favorite,
      shareCount: shareCount,
      author: author,
      tags: tags,
      pages: pages,
      related: related,
      isFollowed: isFollowed,
      copyright: copyright
    )
  }

  func withLikeCount(_ value: Int?) -> VideoDetailModel {
    replacingCounts(like: value, coin: coinCount, favorite: favoriteCount)
  }

  func withCoinCount(_ value: Int?) -> VideoDetailModel {
    replacingCounts(like: likeCount, coin: value, favorite: favoriteCount)
  }

  func withFavoriteCount(_ value: Int?) -> VideoDetailModel {
    replacingCounts(like: likeCount, coin: coinCount, favorite: value)
  }
}

private extension FavoriteFolderModel {
  func withContainsVideo(_ value: Bool) -> FavoriteFolderModel {
    FavoriteFolderModel(
      id: id,
      title: title,
      mediaCount: mediaCount,
      isDefault: isDefault,
      containsVideo: value
    )
  }
}

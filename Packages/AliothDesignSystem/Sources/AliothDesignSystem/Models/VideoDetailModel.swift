import Foundation

/// UP 主摘要。
public struct CreatorSummary: Sendable, Equatable {
  public let mid: Int64
  public let name: String
  public let avatarURL: URL?
  /// 粉丝数；内核没给就是 nil，**不要编造**。
  public let followerCount: Int?

  public init(mid: Int64, name: String, avatarURL: URL? = nil, followerCount: Int? = nil) {
    self.mid = mid
    self.name = name
    self.avatarURL = avatarURL
    self.followerCount = followerCount
  }
}

/// 分 P。
public struct VideoPageModel: Identifiable, Hashable, Sendable {
  /// cid。
  public let id: Int64
  /// 从 1 开始的序号。
  public let index: Int
  public let title: String
  public let duration: TimeInterval?

  public init(id: Int64, index: Int, title: String, duration: TimeInterval? = nil) {
    self.id = id
    self.index = index
    self.title = title
    self.duration = duration
  }
}

/// 视频详情页的展示模型。
public struct VideoDetailModel: Sendable, Equatable {
  public let bvid: String
  public let aid: Int64?
  public let cid: Int64?
  public let title: String
  public let descriptionText: String
  public let coverURL: URL?
  public let duration: TimeInterval?
  public let publishedAt: Date?
  public let views: Int?
  public let danmakuCount: Int?
  public let likeCount: Int?
  public let coinCount: Int?
  public let favoriteCount: Int?
  public let shareCount: Int?
  public let author: CreatorSummary?
  public let tags: [String]
  public let pages: [VideoPageModel]
  public let related: [VideoCardModel]
  /// nil 表示来源没给这个字段。
  public let isFollowed: Bool?
  /// 1 自制 / 2 转载；决定投币上限。
  public let copyright: Int?

  /// 转载稿件最多投 1 枚币，自制最多 2 枚。
  public var maxCoins: Int { copyright == 2 ? 1 : 2 }

  public init(
    bvid: String, aid: Int64? = nil, cid: Int64? = nil, title: String, descriptionText: String = "",
    coverURL: URL? = nil, duration: TimeInterval? = nil, publishedAt: Date? = nil,
    views: Int? = nil, danmakuCount: Int? = nil, likeCount: Int? = nil, coinCount: Int? = nil,
    favoriteCount: Int? = nil, shareCount: Int? = nil, author: CreatorSummary? = nil,
    tags: [String] = [], pages: [VideoPageModel] = [], related: [VideoCardModel] = [],
    isFollowed: Bool? = nil, copyright: Int? = nil
  ) {
    self.bvid = bvid
    self.aid = aid
    self.cid = cid
    self.title = title
    self.descriptionText = descriptionText
    self.coverURL = coverURL
    self.duration = duration
    self.publishedAt = publishedAt
    self.views = views
    self.danmakuCount = danmakuCount
    self.likeCount = likeCount
    self.coinCount = coinCount
    self.favoriteCount = favoriteCount
    self.shareCount = shareCount
    self.author = author
    self.tags = tags
    self.pages = pages
    self.related = related
    self.isFollowed = isFollowed
    self.copyright = copyright
  }
}

/// 互动状态。
public struct EngagementState: Sendable, Equatable {
  public var isLiked: Bool
  public var isCoined: Bool
  /// 已投币数。内核只解出 0/1，**无法区分已投 1 币还是 2 币**。
  public var coinedCount: Int?
  public var isFavorited: Bool
  public var isInWatchLater: Bool

  public init(
    isLiked: Bool = false, isCoined: Bool = false, coinedCount: Int? = nil,
    isFavorited: Bool = false, isInWatchLater: Bool = false
  ) {
    self.isLiked = isLiked
    self.isCoined = isCoined
    self.coinedCount = coinedCount
    self.isFavorited = isFavorited
    self.isInWatchLater = isInWatchLater
  }
}

/// 收藏夹。
public struct FavoriteFolderModel: Identifiable, Hashable, Sendable {
  public let id: Int64
  public let title: String
  public let mediaCount: Int?
  public let isDefault: Bool
  /// 该稿件当前是否已在这个收藏夹里（内核 `Folder.fav_state == 1`）。
  public let containsVideo: Bool

  public init(
    id: Int64, title: String, mediaCount: Int? = nil, isDefault: Bool = false,
    containsVideo: Bool = false
  ) {
    self.id = id
    self.title = title
    self.mediaCount = mediaCount
    self.isDefault = isDefault
    self.containsVideo = containsVideo
  }
}

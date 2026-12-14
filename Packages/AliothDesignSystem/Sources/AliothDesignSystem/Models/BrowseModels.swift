import Foundation

// MARK: - 分区

/// 内容分区入口（静态表，来自内核 `VideoSearchOptions.zones` 的 `(tid, 名称)`）。
///
/// 分区页只负责展示，点击后按 `id` 取 `/x/web-interface/ranking/v2` 的分区榜；
/// 内核没有服务端分区树接口，这里不编造任何额外字段。
public struct PartitionModel: Identifiable, Hashable, Sendable {
  /// 分区 id（内核 `zones` 的 `tid`，同时也是分区榜的 `rid`）。
  public let id: Int64
  public let title: String
  /// 网格图标，由 App 适配层按分区名挑选。
  public let systemImage: String

  /// `0` 是「全部分区 / 全站」。
  public var isAll: Bool { id == 0 }

  public init(id: Int64, title: String, systemImage: String = "square.grid.2x2") {
    self.id = id
    self.title = title
    self.systemImage = systemImage
  }
}

// MARK: - 番剧 / 影视索引

/// 番剧 / 影视索引卡片（内核 `Season` 的展示子集）。
///
/// `nextPage` 之类的分页游标由 `SeasonPage` 承担；这里只放卡片需要的字段。
public struct SeasonCardModel: Identifiable, Hashable, Sendable {
  /// `season_id`。
  public let id: Int64
  public let title: String
  public let coverURL: URL?
  /// 更新进度 / 播出信息（内核 `Season.watchLabel`）。
  public let subtitle: String?
  /// 角标文案（内核 `Season.badge`，例如「会员专享」）。
  public let badge: String?
  /// 其余标签（内核 `Season.cardLabels`），已去重。
  public let labels: [String]

  public init(
    id: Int64,
    title: String,
    coverURL: URL? = nil,
    subtitle: String? = nil,
    badge: String? = nil,
    labels: [String] = []
  ) {
    self.id = id
    self.title = title
    self.coverURL = coverURL
    self.subtitle = subtitle
    self.badge = badge
    self.labels = labels
  }
}

/// 番剧 / 影视索引的一页。
public struct SeasonPage: Sendable, Equatable {
  public let items: [SeasonCardModel]
  /// 下一页页码；nil 表示没有下一页。
  public let nextPage: Int?

  public init(items: [SeasonCardModel], nextPage: Int? = nil) {
    self.items = items
    self.nextPage = nextPage
  }

  public static let empty = SeasonPage(items: [])
}

// MARK: - 番剧 / 影视详情

/// 评分。
public struct SeasonRatingModel: Sendable, Equatable, Hashable {
  public let score: Double
  public let count: Int?

  public init(score: Double, count: Int? = nil) {
    self.score = score
    self.count = count
  }
}

/// 一集。
///
/// 是否能播**只认内核 `Episode.catalogPlayable`**，视图不再自行推断版权或地区。
public struct SeasonEpisodeModel: Identifiable, Hashable, Sendable {
  /// `ep_id`（内核 `Episode.id`）。
  public let id: Int64
  public let title: String
  public let badge: String?
  public let coverURL: URL?
  public let duration: TimeInterval?
  public let isPlayable: Bool
  /// 不可播放的原因（内核 `Episode.accessReason`）；能播时为 nil。
  public let accessReason: String?

  public init(
    id: Int64,
    title: String,
    badge: String? = nil,
    coverURL: URL? = nil,
    duration: TimeInterval? = nil,
    isPlayable: Bool = false,
    accessReason: String? = nil
  ) {
    self.id = id
    self.title = title
    self.badge = badge
    self.coverURL = coverURL
    self.duration = duration
    self.isPlayable = isPlayable
    self.accessReason = accessReason
  }
}

/// 选集分组（正片 / PV / 花絮……）。
public struct SeasonGroupModel: Identifiable, Hashable, Sendable {
  public let id: Int
  public let title: String
  public let episodes: [SeasonEpisodeModel]

  public init(id: Int, title: String, episodes: [SeasonEpisodeModel]) {
    self.id = id
    self.title = title
    self.episodes = episodes
  }
}

/// 番剧 / 影视详情页的展示模型。
public struct SeasonDetailModel: Sendable, Equatable {
  /// `season_id`；未知时回落内核传入的请求 id。
  public let id: Int64
  public let title: String
  /// 季标题（内核 `SeasonInfo.season_title`），可能为空。
  public let subtitle: String?
  public let coverURL: URL?
  /// 简介（内核 `SeasonInfo.evaluate`）。
  public let summary: String?
  public let rating: SeasonRatingModel?
  public let styles: [String]
  public let areas: [String]
  public let badge: String?
  public let views: Int64?
  public let groups: [SeasonGroupModel]
  /// 整剧限制（地区 / 版权）；非 nil 时每一集也会在适配层被标成不可播。
  public let restriction: String?
  /// nil 表示未登录或来源没给（**不要当成未追番**）。
  public var isFollowed: Bool?

  public var playableEpisodeCount: Int {
    groups.reduce(0) { $0 + $1.episodes.filter(\.isPlayable).count }
  }

  public init(
    id: Int64,
    title: String,
    subtitle: String? = nil,
    coverURL: URL? = nil,
    summary: String? = nil,
    rating: SeasonRatingModel? = nil,
    styles: [String] = [],
    areas: [String] = [],
    badge: String? = nil,
    views: Int64? = nil,
    groups: [SeasonGroupModel] = [],
    restriction: String? = nil,
    isFollowed: Bool? = nil
  ) {
    self.id = id
    self.title = title
    self.subtitle = subtitle
    self.coverURL = coverURL
    self.summary = summary
    self.rating = rating
    self.styles = styles
    self.areas = areas
    self.badge = badge
    self.views = views
    self.groups = groups
    self.restriction = restriction
    self.isFollowed = isFollowed
  }
}

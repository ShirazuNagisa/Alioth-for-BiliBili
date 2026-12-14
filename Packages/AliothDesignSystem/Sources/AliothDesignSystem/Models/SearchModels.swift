import Foundation

/// 搜索域。与内核 `SearchDomain` 一一对应。
///
/// 内核 `tabs` 里没有 `.video`（原版把视频放在「综合」下），但它仍是合法 domain；
/// App 在用户给「综合」加排序/时长筛选时会切到 `.video`，保证第一页就带筛选。
public enum SearchScope: String, CaseIterable, Identifiable, Hashable, Sendable {
  case mixed
  case video
  case bangumi
  case cinema
  case live
  case creator
  case article

  public var id: Self { self }
}

/// 视频排序。`rawValue` 直接是内核 `order` 白名单键。
public enum SearchOrder: String, CaseIterable, Identifiable, Hashable, Sendable {
  case totalrank
  case click
  case pubdate

  public var id: Self { self }
}

/// 时长筛选。`rawValue` 是内核 `duration` 白名单取值。
public enum SearchDuration: Int, CaseIterable, Identifiable, Hashable, Sendable {
  /// 全部时长。
  case any = 0
  /// 10 分钟以内。
  case brief = 1
  /// 10–30 分钟。
  case medium = 2
  /// 30–60 分钟。
  case long = 3
  /// 60 分钟以上。
  case extended = 4

  public var id: Self { self }
}

/// 综合 / 视频域共用的筛选条件。
public struct SearchFilters: Hashable, Sendable {
  public var order: SearchOrder
  public var duration: SearchDuration

  public init(order: SearchOrder = .totalrank, duration: SearchDuration = .any) {
    self.order = order
    self.duration = duration
  }

  /// 任一筛选生效；为 false 时界面不显示「重置」。
  public var isActive: Bool { order != .totalrank || duration != .any }
}

/// 热搜榜条目。`keyword` 用于搜索，`title` 用于展示（`show_name` 优先）。
public struct SearchTrend: Identifiable, Hashable, Sendable {
  public let keyword: String
  public let title: String

  public init(keyword: String, title: String) {
    self.keyword = keyword
    self.title = title
  }

  public var id: String { keyword }
}

/// UP 主结果。`meta` 是内核拼好的「等级 · 粉丝 · 稿件 · 认证」摘要。
public struct SearchPersonModel: Identifiable, Hashable, Sendable {
  public let mid: Int64
  public let name: String
  public let avatarURL: URL?
  public let meta: String
  /// 正在直播时的直播间号；nil 表示没在播。
  public let liveRoomID: Int64?
  /// 搜索结果附带的三个代表稿件；当前行式布局不展示，留给后续入口。
  public let uploads: [VideoCardModel]

  public init(
    mid: Int64,
    name: String,
    avatarURL: URL? = nil,
    meta: String = "",
    liveRoomID: Int64? = nil,
    uploads: [VideoCardModel] = []
  ) {
    self.mid = mid
    self.name = name
    self.avatarURL = avatarURL
    self.meta = meta
    self.liveRoomID = liveRoomID
    self.uploads = uploads
  }

  public var id: Int64 { mid }
  public var isLive: Bool { liveRoomID != nil }
}

/// 行式结果的可导航目标。
///
/// `.unsupported` 用于内核能解析、但当前没有路由也没有可信 Web 地址的结果
/// （课程、赛事、剧集、音乐等）；界面把它做成不可点，不猜一个可能 404 的链接。
public enum SearchLinkKind: Hashable, Sendable {
  case season(Int64)
  case room(Int64)
  case creator(Int64)
  case article(Int64)
  case video(bvid: String, cid: Int64?)
  case web(URL)
  case unsupported
}

/// 番剧 / 影视 / 直播 / 专栏 / 外链的行式结果。
public struct SearchLinkModel: Identifiable, Hashable, Sendable {
  public let id: String
  public let kind: SearchLinkKind
  public let title: String
  public let coverURL: URL?
  /// 内核已经拼好的摘要（用「 · 」分段）；空串表示来源没有副信息。
  public let description: String

  public init(
    id: String,
    kind: SearchLinkKind,
    title: String,
    coverURL: URL? = nil,
    description: String = ""
  ) {
    self.id = id
    self.kind = kind
    self.title = title
    self.coverURL = coverURL
    self.description = description
  }
}

/// 一条搜索结果。视频带完整卡片模型，其余统一成行式模型。
public enum SearchResultItem: Identifiable, Hashable, Sendable {
  /// `id` 用内核 `SearchHit.id`（`v`+bvid / `r`+room …），同一稿件跨域也不会撞。
  case video(id: String, card: VideoCardModel)
  case person(SearchPersonModel)
  case link(SearchLinkModel)

  public var id: String {
    switch self {
    case .video(let id, _): return id
    case .person(let person): return "u\(person.mid)"
    case .link(let link): return link.id
    }
  }
}

/// 一页搜索结果。
public struct SearchPage: Hashable, Sendable {
  public let items: [SearchResultItem]
  /// 下一页页码；nil 表示到底了。
  public let nextPage: Int?
  /// 内核 `reportedTotal`，可能为 nil（综合页没有稳定总数）。
  public let total: Int?

  public init(items: [SearchResultItem] = [], nextPage: Int? = nil, total: Int? = nil) {
    self.items = items
    self.nextPage = nextPage
    self.total = total
  }

  public static let empty = SearchPage()
  public var isEmpty: Bool { items.isEmpty }
}

/// 搜索失败。`continuationURL` 非空表示命中风控，需要去网页验证。
///
/// 内核 `ServiceError` 是 App 模块内部类型，适配层在跨契约前转成它。
public struct SearchFailure: LocalizedError, Hashable, Sendable {
  public let message: String
  public let continuationURL: URL?

  public init(message: String, continuationURL: URL? = nil) {
    self.message = message
    self.continuationURL = continuationURL
  }

  public var isRiskControl: Bool { continuationURL != nil }
  public var errorDescription: String? { message }
}

/// 一次搜索历史的写操作。
public enum SearchHistoryChange: Hashable, Sendable {
  case record(String)
  case remove(String)
  case clear
}

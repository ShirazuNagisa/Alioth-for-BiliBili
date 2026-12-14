import Foundation

/// 媒体库列表行的展示模型。
///
/// 内核 `ProfileShelfItem` / `FavoriteMedia` / `Creator` 在 App 适配层映射成它；
/// 视图层只认这个类型，不引用内核模型，`#Preview` 可以用 mock 完全脱离内核。
public struct LibraryRowModel: Identifiable, Hashable, Sendable {
  /// 稳定 id（内核条目 id / `creator:<mid>`），列表 diff 依赖它。
  public let id: String
  public let title: String
  /// 作者、数量、进度等副行文案；nil 表示没有可展示的信息。
  public let subtitle: String?
  public let coverURL: URL?
  /// 播放进度 0…1；nil 表示来源没有给（稍后再看/收藏就没有）。
  public let progress: Double?
  /// 「已失效」「暂不支持」这类状态标签；nil 表示正常条目。
  public let badge: String?
  public let target: LibraryTarget

  public init(
    id: String,
    title: String,
    subtitle: String? = nil,
    coverURL: URL? = nil,
    progress: Double? = nil,
    badge: String? = nil,
    target: LibraryTarget
  ) {
    self.id = id
    self.title = title
    self.subtitle = subtitle
    self.coverURL = coverURL
    self.progress = progress
    self.badge = badge
    self.target = target
  }

  /// 条目本身没有可打开的目的地（失效、音频、课程等），界面显示灰态。
  public var isUnavailable: Bool { target.isUnavailable }
}

/// 媒体库条目点击后的目的地。
///
/// 与 `Route` 一一对应，但放在展示模型里让 App 层决定怎么转成路由；
/// 内核没有对应页面的类型（音频、课程、番剧单集等）统一落到 `.unavailable`，
/// 不猜一个近似页面。
public enum LibraryTarget: Hashable, Sendable {
  case video(bvid: String, cid: Int64?)
  case season(id: Int64)
  case folder(id: Int64)
  case creator(mid: Int64)
  case live(roomID: Int64)
  case unavailable

  public var isUnavailable: Bool {
    if case .unavailable = self { return true }
    return false
  }
}

/// 媒体库一次读取的结果。
///
/// `nextCursor` 是内核返回的不透明游标（历史是 `"max:view_at"`，其余是页号），
/// ViewModel **原样回传**，不要在展示层解析或自己拼页号。
public struct LibraryPage: Sendable, Equatable {
  public var items: [LibraryRowModel]
  public var nextCursor: String?
  /// 服务端报告的总数；来源没给就是 nil，不推算。
  public var total: Int?

  public init(
    items: [LibraryRowModel] = [],
    nextCursor: String? = nil,
    total: Int? = nil
  ) {
    self.items = items
    self.nextCursor = nextCursor
    self.total = total
  }

  public static let empty = LibraryPage()
}

import Foundation

/// 列表卡片的统一展示模型。
///
/// 内核 `Video` 在适配层映射成它；视图层只认这个类型，不引用内核模型，
/// 因此 `#Preview` 可以用 mock 数据完全脱离内核。
public struct VideoCardModel: Identifiable, Hashable, Sendable {
  /// 稳定 id，优先 bvid，缺失时退化为 `aid:<aid>`。LazyVGrid 的 diff 依赖它，**不要**用随机值。
  public let id: String
  public let bvid: String
  public let aid: Int64?
  public let cid: Int64?
  public let title: String
  public let coverURL: URL?
  /// 时长（秒）。nil 表示未知，卡片不显示角标。
  public let duration: TimeInterval?
  public let authorID: Int64?
  public let authorName: String
  public let authorAvatarURL: URL?
  public let views: Int?
  public let danmakuCount: Int?
  public let publishedAt: Date?
  /// nil 表示来源未提供该字段（移动端推荐流就没有），UI 不应把它当成 false。
  public let isFollowed: Bool?

  public init(
    bvid: String,
    aid: Int64? = nil,
    cid: Int64? = nil,
    title: String,
    coverURL: URL? = nil,
    duration: TimeInterval? = nil,
    authorID: Int64? = nil,
    authorName: String,
    authorAvatarURL: URL? = nil,
    views: Int? = nil,
    danmakuCount: Int? = nil,
    publishedAt: Date? = nil,
    isFollowed: Bool? = nil
  ) {
    self.id = bvid.isEmpty ? "aid:\(aid.map(String.init) ?? "0")" : bvid
    self.bvid = bvid
    self.aid = aid
    self.cid = cid
    self.title = title
    self.coverURL = coverURL
    self.duration = duration
    self.authorID = authorID
    self.authorName = authorName
    self.authorAvatarURL = authorAvatarURL
    self.views = views
    self.danmakuCount = danmakuCount
    self.publishedAt = publishedAt
    self.isFollowed = isFollowed
  }
}

/// 卡片长按菜单里的一个动作。文案由调用方给（本地化在 App 的 String Catalog），
/// 设计系统不自带字符串。
public struct VideoCardMenuAction: Identifiable, Sendable {
  public let id: String
  public let title: String
  public let systemImage: String
  public let isDestructive: Bool
  public let handler: @MainActor @Sendable () -> Void

  public init(
    id: String,
    title: String,
    systemImage: String,
    isDestructive: Bool = false,
    handler: @escaping @MainActor @Sendable () -> Void
  ) {
    self.id = id
    self.title = title
    self.systemImage = systemImage
    self.isDestructive = isDestructive
    self.handler = handler
  }
}

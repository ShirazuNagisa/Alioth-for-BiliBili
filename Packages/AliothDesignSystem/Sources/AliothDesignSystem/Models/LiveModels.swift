import Foundation

/// 直播目录里的一个直播间。
///
/// 内核 `LiveRoom` 在 App 适配层映射成它；视图只认本类型，因此 `#Preview`
/// 可以直接喂 mock，完全不碰内核。字段缺失就是 nil，**不编造**：
/// 目录接口不返回开播状态，这里也不提供「直播中」标记。
public struct LiveRoomModel: Identifiable, Hashable, Sendable {
  /// 房间号（内核 `roomid`）。
  public let id: Int64
  public let title: String
  /// 主播昵称；接口缺失时为 nil，界面只展示标题。
  public let anchorName: String?
  /// 封面：接口依次给 `cover` / `system_cover` / `user_cover`，取第一个合法地址。
  public let coverURL: URL?

  public init(id: Int64, title: String, anchorName: String? = nil, coverURL: URL? = nil) {
    self.id = id
    self.title = title
    self.anchorName = anchorName
    self.coverURL = coverURL
  }
}

/// 直播目录上的一级分区（筛选 chips）。
///
/// 来源是内核 `liveAreaSections` 的两级分区树，只取一级分区名与它的 `parent`
/// 编号；二级子分区不在本阶段展示。
public struct LiveAreaModel: Identifiable, Hashable, Sendable {
  /// 稳定 id：`parent:<一级分区编号>`。
  public let id: String
  public let name: String
  /// 内核 `rooms(area:child:)` 的 `area` 参数（一级分区编号）。
  public let parent: Int

  public init(parent: Int, name: String) {
    self.parent = parent
    self.name = name
    self.id = "parent:\(parent)"
  }
}

/// 直播间头部信息（房间标题 / 主播 / 封面 / 观看人数文案）。
///
/// 由内核 `roomInfo(roomid:owner:)` 的 `LiveRoomHeader` 映射而来；
/// 任何一项缺失都是 nil，界面据此隐藏对应行，不拿列表里的旧数据冒充。
public struct LiveRoomDetailModel: Hashable, Sendable {
  public let roomID: Int64
  public let title: String?
  public let anchorName: String?
  public let anchorAvatarURL: URL?
  public let coverURL: URL?
  /// 「N 万人看过」这类**服务端文案**（`watched_show.text_large`），原样展示。
  public let watchedText: String?

  public init(
    roomID: Int64,
    title: String? = nil,
    anchorName: String? = nil,
    anchorAvatarURL: URL? = nil,
    coverURL: URL? = nil,
    watchedText: String? = nil
  ) {
    self.roomID = roomID
    self.title = title
    self.anchorName = anchorName
    self.anchorAvatarURL = anchorAvatarURL
    self.coverURL = coverURL
    self.watchedText = watchedText
  }
}

/// 一行直播弹幕。
///
/// 内核 `LiveLine` 的展示子集：昵称、正文、是否醒目留言。发送时间、表情、
/// 粉丝牌、举报签名等交互字段本阶段不展示，映射层不搬运。
public struct LiveChatLineModel: Identifiable, Hashable, Sendable {
  /// 内核 `LiveLine.id`（UUID），同一条弹幕在列表里稳定。
  public let id: String
  public let name: String
  public let text: String
  /// 醒目留言（SuperChat）。内核把它也当作一行弹幕塞进 `lines`。
  public let isSuperChat: Bool

  public init(id: String, name: String, text: String, isSuperChat: Bool = false) {
    self.id = id
    self.name = name
    self.text = text
    self.isSuperChat = isSuperChat
  }
}

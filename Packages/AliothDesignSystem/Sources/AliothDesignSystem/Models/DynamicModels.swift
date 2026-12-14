import Foundation

/// 动态卡片上的作者。
///
/// 内核 `DynamicEntry` 在 App 适配层映射成它；视图只认本类型，
/// 因此 `#Preview` 可以直接喂 mock，完全不碰内核。
public struct DynamicAuthor: Hashable, Sendable {
  /// 用户 mid。来源缺失（受限动态、已注销账号）时为 nil，界面只展示不跳转。
  public let id: Int64?
  public let name: String
  public let avatarURL: URL?
  /// 内核判定该作者是否可跳转 UP 主空间；受限账号为 false。
  public let isNavigable: Bool

  public init(id: Int64? = nil, name: String, avatarURL: URL? = nil, isNavigable: Bool = true) {
    self.id = id
    self.name = name
    self.avatarURL = avatarURL
    self.isNavigable = isNavigable
  }
}

/// 动态正文 / 转发的配图。
public struct DynamicPicture: Identifiable, Hashable, Sendable {
  /// 同一条动态里可能出现重复 url，id 由适配层带序号拼出来，保证唯一。
  public let id: String
  public let url: URL

  public init(id: String, url: URL) {
    self.id = id
    self.url = url
  }
}

/// 动态附件（视频 / 合集 / 番剧 / 课程）可以跳去的目的地。
///
/// 只放 App **已有路由** 的两种情况；课程、番剧剧集等没有对应 `Route` 的附件
/// 标记成 `.unavailable`，界面照常展示卡片但不做可点入口——不猜目的地。
public enum DynamicDestination: Hashable, Sendable {
  case video(bvid: String, cid: Int64?)
  case season(id: Int64)
  case unavailable
}

/// 动态附件卡片：一张 16:9 封面 + 标题 + 服务端给的角标 / 时长 / 播放数。
///
/// 所有文本字段都是接口原样返回的字符串（`duration`、`plays`、`danmaku`），
/// 不在这里二次换算，缺字段就是 nil，界面据此隐藏对应行。
public struct DynamicAttachment: Hashable, Sendable {
  public let title: String
  public let coverURL: URL?
  public let durationText: String?
  public let playsText: String?
  public let danmakuText: String?
  public let badge: String?
  public let destination: DynamicDestination

  public init(
    title: String,
    coverURL: URL? = nil,
    durationText: String? = nil,
    playsText: String? = nil,
    danmakuText: String? = nil,
    badge: String? = nil,
    destination: DynamicDestination = .unavailable
  ) {
    self.title = title
    self.coverURL = coverURL
    self.durationText = durationText
    self.playsText = playsText
    self.danmakuText = danmakuText
    self.badge = badge
    self.destination = destination
  }
}

/// 被转发的原动态。
///
/// 只保留列表里看得见的部分：作者、正文、配图、附件。原动态的互动数据、
/// 投票、直播等资源不展开（列表不展示，展开要进详情页，本阶段不做）。
public struct DynamicRepost: Hashable, Sendable {
  /// 原动态作者；受限 / 已删除时为 nil。
  public let author: DynamicAuthor?
  /// 原动态的发布时间文本（同为接口原样字符串）。
  public let publishedText: String?
  public let body: String
  public let pictures: [DynamicPicture]
  public let attachment: DynamicAttachment?

  public init(
    author: DynamicAuthor? = nil,
    publishedText: String? = nil,
    body: String = "",
    pictures: [DynamicPicture] = [],
    attachment: DynamicAttachment? = nil
  ) {
    self.author = author
    self.publishedText = publishedText
    self.body = body
    self.pictures = pictures
    self.attachment = attachment
  }
}

/// 动态列表卡片的统一展示模型。
///
/// 字段全部来自内核 `DynamicEntry`，缺失就是 nil / 空串，**不编造**默认值：
/// 没有配图就不显示宫格，没有附件就不显示附件卡，互动数缺失就不显示对应按钮。
public struct DynamicCardModel: Identifiable, Hashable, Sendable {
  /// 动态 id（内核 `id_str`），列表 diff 依赖它。
  public let id: String
  public let author: DynamicAuthor
  /// 图文（opus）标题；普通动态为 nil。
  public let title: String?
  /// 正文纯文本。接口给的就是纯文本，视图直接 `Text(verbatim:)`，不解析 HTML。
  public let body: String
  /// 「发布时间 · 发布动作（· 头衔）」的整行文本，内核已拼好，这里不再二次格式化。
  public let publishedText: String
  public let pictures: [DynamicPicture]
  public let attachment: DynamicAttachment?
  public let repost: DynamicRepost?
  public let likeCount: Int?
  public let commentCount: Int?
  public let forwardCount: Int?
  /// 当前账号是否已点赞；内核缺失 status 时回落 false，与「未点赞」视觉一致。
  public let isLiked: Bool

  public init(
    id: String,
    author: DynamicAuthor,
    title: String? = nil,
    body: String = "",
    publishedText: String = "",
    pictures: [DynamicPicture] = [],
    attachment: DynamicAttachment? = nil,
    repost: DynamicRepost? = nil,
    likeCount: Int? = nil,
    commentCount: Int? = nil,
    forwardCount: Int? = nil,
    isLiked: Bool = false
  ) {
    self.id = id
    self.author = author
    self.title = title
    self.body = body
    self.publishedText = publishedText
    self.pictures = pictures
    self.attachment = attachment
    self.repost = repost
    self.likeCount = likeCount
    self.commentCount = commentCount
    self.forwardCount = forwardCount
    self.isLiked = isLiked
  }
}

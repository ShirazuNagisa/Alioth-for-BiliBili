import AliothDesignSystem
import Foundation

/// 内核 `DynamicEntry` → 契约 `DynamicCardModel`。
///
/// 视图层只认 `DynamicCardModel`，内核模型不越过适配层。缺字段一律留空 / nil，
/// **不编造**（例如没有配图就不生成占位图，没有互动数就不显示对应按钮）。
///
/// 映射在 `BiliAPI` 的 actor 隔离内调用（见 `DynamicServiceAdapter`）：
/// `DynamicEntry` / `MomentVideo` 不是 `Sendable`，带出 actor 会触发并发警告。
enum DynamicMapper {
  /// 映射一条动态。
  static func map(_ entry: DynamicEntry) -> DynamicCardModel {
    DynamicCardModel(
      id: entry.id,
      author: DynamicAuthor(
        id: entry.authorID,
        name: entry.author,
        avatarURL: entry.authorFace,
        isNavigable: entry.authorNavigable
      ),
      // 普通动态没有 opus 标题，空串与 nil 同义。
      title: entry.opusTitle,
      body: entry.body,
      publishedText: entry.date,
      pictures: pictures(entry.media),
      attachment: entry.card.map(Self.attachment),
      repost: repost(entry),
      likeCount: count(entry.likeCount),
      commentCount: count(entry.commentCount),
      forwardCount: count(entry.forwardCount),
      // `liked` 在内核里已经兜底成 Bool（缺 status 时为 false），没有「未知」态。
      isLiked: entry.liked
    )
  }

  // MARK: - 配图

  /// 配图 id 带序号：同一条动态里允许出现重复 url，`ForEach` 的 id 必须唯一。
  private static func pictures(_ items: [GalleryPicture]) -> [DynamicPicture] {
    items.enumerated().map { index, picture in
      DynamicPicture(id: "\(index)-\(picture.url.absoluteString)", url: picture.url)
    }
  }

  // MARK: - 附件

  private static func attachment(_ card: MomentVideo) -> DynamicAttachment {
    DynamicAttachment(
      title: card.title,
      coverURL: card.cover,
      durationText: card.duration,
      playsText: card.plays,
      danmakuText: card.danmaku,
      badge: card.badge,
      destination: destination(card)
    )
  }

  /// 附件目的地：优先用内核解析出的 `SharedLink`，再看预览视频里的 BV 号。
  ///
  /// - 只有 `.video` / `.season` 能落进 App 现有 `Route`；
  /// - 课程（`.course`）、番剧剧集（`.episode`）没有对应路由，保持 `.unavailable`，
  ///   界面展示但不可点——把 epid 当 season id 用是错的，不做这种映射。
  private static func destination(_ card: MomentVideo) -> DynamicDestination {
    switch card.route {
    case .video(let bvid, let cid):
      if VideoCardMapper.opensVideoDetail(bvid: bvid) {
        return .video(bvid: bvid, cid: cid.map { Int64($0) })
      }
    case .season(let id):
      if id > 0 { return .season(id: id) }
    default:
      break
    }
    // 番剧 / 合集卡片的 `SharedLink` 可能不是视频，但卡片里带 bvid 时优先按视频打开。
    if let bvid = card.preview?.bvid, VideoCardMapper.opensVideoDetail(bvid: bvid) {
      return .video(bvid: bvid, cid: nil)
    }
    return .unavailable
  }

  // MARK: - 转发

  /// 转发内容。原动态被删 / 受限时内核给不出作者与正文，此时整块不显示。
  private static func repost(_ entry: DynamicEntry) -> DynamicRepost? {
    guard entry.originalID != nil else { return nil }

    let author = entry.originalAuthor.map { source in
      DynamicAuthor(
        id: entry.originalAuthorID,
        name: source.uname ?? "",
        avatarURL: source.avatar.flatMap(httpsURL),
        isNavigable: entry.originalNavigable
      )
    }
    let pictures = Self.pictures(entry.originalMedia)
    let attachment = entry.originalCard.map(Self.attachment)
    let body = originalBody(entry)
    let publishedText = entry.originalDate

    // 作者、正文、配图、附件全空说明原动态已不可见，转发行没有可展示的内容。
    let hasAuthor = !(author?.name.isEmpty ?? true)
    guard hasAuthor || !body.isEmpty || !pictures.isEmpty || attachment != nil else { return nil }

    return DynamicRepost(
      author: author,
      publishedText: publishedText?.isEmpty == true ? nil : publishedText,
      body: body,
      pictures: pictures,
      attachment: attachment
    )
  }

  /// 原动态正文：优先用内核拼好的 `summary`，缺失时退回富文本节点的纯文字。
  private static func originalBody(_ entry: DynamicEntry) -> String {
    if let summary = entry.summary?.trimmingCharacters(in: .whitespacesAndNewlines),
      !summary.isEmpty
    {
      return summary
    }
    return entry.originalNodes.map(\.text).joined()
      .trimmingCharacters(in: .whitespacesAndNewlines)
  }

  // MARK: - 计数

  /// 内核计数是 `Int64?`；负数视为脏数据丢弃，超范围按 `Int` 上限截断。
  private static func count(_ value: Int64?) -> Int? {
    guard let value, value >= 0 else { return nil }
    return Int(clamping: value)
  }
}

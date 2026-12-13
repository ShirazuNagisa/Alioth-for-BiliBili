import AliothDesignSystem
import Foundation

/// 内核 `Video` → 契约 `VideoCardModel`。
///
/// 视图层只认 `VideoCardModel`，内核模型不越过适配层；缺字段一律传 nil，
/// **不编造**（移动端推荐流没有 UP 头像与发布时间，Web / 热门流没有 `is_followed`）。
enum VideoCardMapper {
  /// 映射一张卡片。
  static func map(_ video: Video) -> VideoCardModel {
    // `pic` 是非可选 String，空串表示无封面；`httpsURL` 对空串返回 nil。
    let cover = httpsURL(video.pic)
    // 时长优先取稿件自身，缺失时退回第一个分 P。
    let seconds = video.duration ?? video.pages?.first?.duration
    return VideoCardModel(
      bvid: video.bvid,
      aid: video.aid,
      cid: video.cid,
      title: video.title,
      coverURL: cover,
      duration: seconds.map(TimeInterval.init),
      authorID: video.owner?.mid,
      authorName: video.owner?.name ?? "",
      authorAvatarURL: video.owner?.avatar,
      views: video.stat?.view,
      danmakuCount: video.stat?.danmaku,
      publishedAt: video.pubdate.flatMap { $0 > 0 ? Date(timeIntervalSince1970: TimeInterval($0)) : nil },
      // 内核是 0/1 整数，nil 表示来源没给这个字段，不能当成 false。
      isFollowed: video.is_followed.map { $0 == 1 }
    )
  }

  /// 这张卡片能否点进视频详情。
  ///
  /// **坑**：移动端推荐流的 `bvid` 可能是**原始 URI 字符串**而不是 BV 号——
  /// `MobileFeed.Entry` 在「没有合法 BV 号、也没有 aid、但 uri 能解析」时会
  /// 直接把 `uri` 写进 `bvid`。这类卡片没有 BV 号，目的地 `.video(bvid:cid:)` 无法构造，
  /// 视图层必须给它们传 `onTap: nil`。
  ///
  /// 判定只用 bvid：契约 `VideoCardModel` / `FeedSnapshot` 带不走内核的
  /// `recommendationOpensVideo`，而能落进 `bvid` 的 URI 卡片必然过不了 BV 号校验。
  static func opensVideoDetail(bvid: String) -> Bool {
    ArchiveNumber.av(bvid) != nil
  }
}

import Foundation

/// `#Preview` 用的 mock 展示模型。
///
/// 完全脱离内核：视图只认 `VideoCardModel` / `VideoCardMenuAction`，
/// 所以这些 fixture 可以直接喂给任何组件。
///
/// 文案是**示例数据**（调用方那一侧的东西），不是组件自带的可见文案；
/// 组件本身不带任何语言相关字符串。
public enum PreviewFixtures {
  /// 假封面地址。`PreviewArtworkLoader` 不联网，只按 url 生成渐变图。
  public static let artworkURLs: [URL] = (0..<6).compactMap {
    URL(string: "https://artwork.preview.invalid/cover/\($0).png")
  }

  public static let videos: [VideoCardModel] = [
    VideoCardModel(
      bvid: "BV1preview001",
      aid: 1,
      cid: 101,
      title: "A Very Long Video Title That Wraps Onto Two Lines For Sure",
      coverURL: artworkURLs[0],
      duration: 75,
      authorID: 1,
      authorName: "Creator One",
      authorAvatarURL: artworkURLs[0],
      views: 12_345,
      danmakuCount: 234,
      publishedAt: Date(timeIntervalSinceNow: -3_600 * 5)
    ),
    VideoCardModel(
      bvid: "BV1preview002",
      aid: 2,
      cid: 102,
      title: "Short Title",
      coverURL: artworkURLs[1],
      duration: 3_725,
      authorID: 2,
      authorName: "Creator Two",
      authorAvatarURL: artworkURLs[1],
      views: 1_234_567,
      danmakuCount: 9_876,
      publishedAt: Date(timeIntervalSinceNow: -3_600 * 30)
    ),
    VideoCardModel(
      bvid: "BV1preview003",
      aid: 3,
      cid: 103,
      title: "No Duration And No Views",
      coverURL: artworkURLs[2],
      authorID: 3,
      authorName: "Creator Three",
      authorAvatarURL: artworkURLs[2]
    ),
    VideoCardModel(
      bvid: "BV1preview004",
      aid: 4,
      cid: 104,
      title: "Missing Cover",
      duration: 600,
      authorID: 4,
      authorName: "Creator Four",
      views: 999,
      publishedAt: Date(timeIntervalSinceNow: -3_600 * 24 * 40)
    ),
    VideoCardModel(
      bvid: "BV1preview005",
      aid: 5,
      cid: 105,
      title: "Another Card With A Reasonably Long Title",
      coverURL: artworkURLs[4],
      duration: 59,
      authorID: 5,
      authorName: "Creator Five",
      authorAvatarURL: artworkURLs[4],
      views: 123_456_789,
      publishedAt: Date(timeIntervalSinceNow: -3_600 * 24 * 400)
    ),
    VideoCardModel(
      bvid: "BV1preview006",
      aid: 6,
      cid: 106,
      title: "Hour Long",
      coverURL: artworkURLs[5],
      duration: 36_000,
      authorID: 6,
      authorName: "Creator Six",
      authorAvatarURL: artworkURLs[5],
      views: 1_000,
      publishedAt: Date(timeIntervalSinceNow: -30)
    )
  ]

  public static let menuActions: [VideoCardMenuAction] = [
    VideoCardMenuAction(id: "watch-later", title: "Watch Later", systemImage: "clock") {},
    VideoCardMenuAction(id: "share", title: "Share", systemImage: "square.and.arrow.up") {},
    VideoCardMenuAction(
      id: "not-interested",
      title: "Not Interested",
      systemImage: "hand.thumbsdown",
      isDestructive: true
    ) {}
  ]
}

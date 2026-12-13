import AliothDesignSystem
import SwiftUI

// `#Preview` 用的详情 mock：完全内存状态，不联网、不碰内核。
// 播放器复用 `PreviewPlaybackService`，评论复用 `PreviewCommentService`。

@MainActor
final class PreviewVideoDetailService: VideoDetailService {
  private let signedIn: Bool
  private let failing: Bool
  private var engagementState: EngagementState
  private var isFollowing: Bool
  private var folders: [FavoriteFolderModel]

  init(signedIn: Bool = true, failing: Bool = false) {
    self.signedIn = signedIn
    self.failing = failing
    self.engagementState =
      signedIn
      ? EngagementState(isCoined: false, coinedCount: 0, isFavorited: true)
      : EngagementState()
    self.isFollowing = signedIn
    self.folders = [
      FavoriteFolderModel(
        id: 1, title: "默认收藏夹", mediaCount: 128, isDefault: true, containsVideo: true),
      FavoriteFolderModel(id: 2, title: "稍后细看", mediaCount: 24, containsVideo: false),
      FavoriteFolderModel(id: 3, title: "算法与推荐", mediaCount: 9, containsVideo: false),
    ]
  }

  func detail(bvid: String) async throws -> VideoDetailModel {
    if failing { throw ServiceError("预览：详情加载失败") }
    return VideoDetailPreviewData.model(signedIn: signedIn, isFollowed: isFollowing)
  }

  func engagement(bvid: String) async throws -> EngagementState {
    engagementState
  }

  func setLike(bvid: String, aid: Int64?, on: Bool) async throws {
    if failing { throw ServiceError("预览：点赞失败") }
    engagementState.isLiked = on
  }

  func addCoins(bvid: String, aid: Int64?, count: Int, withLike: Bool) async throws {
    if failing { throw ServiceError("预览：投币失败") }
    let already = engagementState.coinedCount ?? 0
    engagementState.isCoined = true
    engagementState.coinedCount = min(2, already + count)
  }

  func setWatchLater(bvid: String, aid: Int64?, add: Bool) async throws {}

  func setFollow(mid: Int64, following: Bool) async throws {
    if failing { throw ServiceError("预览：关注失败") }
    isFollowing = following
  }

  func favoriteFolders(bvid: String) async throws -> [FavoriteFolderModel] {
    if failing { throw ServiceError("预览：收藏夹加载失败") }
    return folders
  }

  func setFavorite(bvid: String, aid: Int64?, add: [Int64], remove: [Int64]) async throws {
    if failing { throw ServiceError("预览：收藏失败") }
    folders = folders.map { folder in
      if add.contains(folder.id) {
        return FavoriteFolderModel(
          id: folder.id, title: folder.title, mediaCount: folder.mediaCount,
          isDefault: folder.isDefault, containsVideo: true)
      }
      if remove.contains(folder.id) {
        return FavoriteFolderModel(
          id: folder.id, title: folder.title, mediaCount: folder.mediaCount,
          isDefault: folder.isDefault, containsVideo: false)
      }
      return folder
    }
    engagementState.isFavorited = folders.contains { $0.containsVideo }
  }
}

/// 预览数据。文案是示例数据，不是组件自带字符串。
@MainActor
enum VideoDetailPreviewData {
  static func model(signedIn: Bool, isFollowed: Bool) -> VideoDetailModel {
    VideoDetailModel(
      bvid: "BV1preview001",
      aid: 10_001,
      cid: 101,
      title: "一小时带你理清推荐算法：从冷启动到兴趣探索（示例数据）",
      descriptionText: """
        这期视频用一条完整的链路讲清首页推荐是怎么形成的：先看冷启动阶段如何用少量行为\
        估计兴趣，再看探索与利用怎么平衡，最后用一个可复现的小例子走一遍。

        时间轴：
        00:00 先导片
        07:00 冷启动
        21:30 兴趣探索
        33:40 拆开推荐系统
        """,
      coverURL: PreviewFixtures.artworkURLs[0],
      duration: 3_725,
      publishedAt: Date(timeIntervalSinceNow: -3_600 * 26),
      views: 1_234_567,
      danmakuCount: 9_876,
      likeCount: 88_888,
      coinCount: 12_345,
      favoriteCount: 23_456,
      shareCount: 1_024,
      author: CreatorSummary(
        mid: 1,
        name: "预览 UP 主",
        avatarURL: PreviewFixtures.artworkURLs[1],
        followerCount: signedIn ? 456_789 : nil
      ),
      tags: ["科技", "算法", "推荐系统", "长视频"],
      pages: [
        VideoPageModel(id: 101, index: 1, title: "先导片：为什么你的首页总在变", duration: 420),
        VideoPageModel(id: 102, index: 2, title: "冷启动与兴趣探索", duration: 1_290),
        VideoPageModel(id: 103, index: 3, title: "把推荐系统拆开看", duration: 2_015),
      ],
      related: PreviewFixtures.videos,
      isFollowed: signedIn ? isFollowed : nil,
      copyright: 1
    )
  }
}

// MARK: - Previews

#Preview("详情 · 已登录") {
  NavigationStack {
    VideoDetailView(
      bvid: "BV1preview001",
      cid: nil,
      detailService: PreviewVideoDetailService(signedIn: true),
      playbackService: PreviewPlaybackService(),
      commentService: PreviewCommentService()
    )
  }
  .environment(
    \.accountModel,
    AccountModel.preview(.signedIn(AccountSummary(uid: "2", name: "预览账号")))
  )
  .previewArtworkLoader()
}

#Preview("详情 · 未登录") {
  NavigationStack {
    VideoDetailView(
      bvid: "BV1preview001",
      cid: nil,
      detailService: PreviewVideoDetailService(signedIn: false),
      playbackService: PreviewPlaybackService(),
      commentService: PreviewCommentService()
    )
  }
  .environment(\.accountModel, AccountModel.preview(.guest))
  .previewArtworkLoader()
}

#Preview("详情 · 加载失败") {
  NavigationStack {
    VideoDetailView(
      bvid: "BV1preview001",
      cid: nil,
      detailService: PreviewVideoDetailService(failing: true),
      playbackService: PreviewPlaybackService(),
      commentService: PreviewCommentService()
    )
  }
  .environment(
    \.accountModel,
    AccountModel.preview(.signedIn(AccountSummary(uid: "2", name: "预览账号")))
  )
  .previewArtworkLoader()
}

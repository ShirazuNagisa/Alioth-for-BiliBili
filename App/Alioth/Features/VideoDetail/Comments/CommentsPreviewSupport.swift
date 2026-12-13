import AliothDesignSystem
import Foundation

// `#Preview` 用的评论 mock：不联网、不碰内核。
// 一级评论分两页返回，方便预览分页；楼中楼返回「根评论 + 两条子回复」。

@MainActor
final class PreviewCommentService: CommentService {
  private let empty: Bool
  private let failing: Bool

  private var sent: [CommentModel] = []
  private var sentReplies: [Int64: [CommentModel]] = [:]
  private var nextID: Int64 = 9_000

  init(empty: Bool = false, failing: Bool = false) {
    self.empty = empty
    self.failing = failing
  }

  func comments(oid: Int64, type: Int, sort: CommentSort, cursor: String?) async throws
    -> CommentPage
  {
    if failing { throw ServiceError("预览：评论加载失败") }
    if empty { return CommentPage(items: []) }
    if cursor == nil {
      return CommentPage(
        items: sent + CommentPreviewData.topLevel,
        nextCursor: CommentPreviewData.more.isEmpty ? nil : "preview-2",
        total: sent.count + CommentPreviewData.topLevel.count + CommentPreviewData.more.count
      )
    }
    return CommentPage(items: CommentPreviewData.more, nextCursor: nil)
  }

  func replies(oid: Int64, type: Int, root: Int64, cursor: String?) async throws -> CommentPage {
    if failing { throw ServiceError("预览：评论加载失败") }
    if empty { return CommentPage(items: []) }

    let head = CommentPreviewData.topLevel.first { $0.id == root }
      ?? CommentModel(
        id: root, authorName: "预览用户", authorAvatarURL: CommentPreviewData.avatars[0],
        content: "楼中楼的根评论。", publishedAt: .now.addingTimeInterval(-3_600), likeCount: 3,
        replyCount: 2)
    let rows = [head] + CommentPreviewData.nested + (sentReplies[root] ?? [])
    return CommentPage(items: rows, nextCursor: nil)
  }

  func send(
    oid: Int64, type: Int, root: Int64?, parent: Int64?, text: String, targetName: String?,
    share: Bool
  ) async throws {
    if failing { throw ServiceError("预览：发送失败") }

    nextID += 1
    let item = CommentModel(
      id: nextID,
      authorName: "我",
      authorAvatarURL: CommentPreviewData.avatars[0],
      content: text,
      publishedAt: .now,
      rootID: root,
      parentID: parent
    )
    if let root {
      sentReplies[root, default: []].append(item)
    } else {
      sent.insert(item, at: 0)
    }
  }

  func setLike(oid: Int64, type: Int, rpid: Int64, on: Bool) async throws {
    if failing { throw ServiceError("预览：点赞失败") }
  }
}

/// 预览数据与模型工厂。文案是示例数据，不是组件自带字符串。
@MainActor
enum CommentPreviewData {
  static let avatars: [URL] = PreviewFixtures.artworkURLs

  static let topLevel: [CommentModel] = [
    CommentModel(
      id: 1_001,
      authorID: 11,
      authorName: "阿凉",
      authorAvatarURL: avatars[0],
      content: "这期讲得很清楚，尤其是后半段对推荐机制的解释。",
      publishedAt: .now.addingTimeInterval(-3_600 * 5),
      likeCount: 128,
      replyCount: 2,
      isLiked: false
    ),
    CommentModel(
      id: 1_002,
      authorID: 12,
      authorName: "小满",
      authorAvatarURL: avatars[1],
      content: "补充一个细节：热门排序下置顶评论会排在最前面。",
      publishedAt: .now.addingTimeInterval(-3_600 * 9),
      likeCount: 32,
      replyCount: 0,
      isLiked: true
    ),
    CommentModel(
      id: 1_003,
      authorID: 13,
      authorName: "夜航船",
      authorAvatarURL: avatars[2],
      content: "已三连，期待下一期。",
      publishedAt: .now.addingTimeInterval(-3_600 * 26),
      likeCount: 5,
      replyCount: 0
    ),
  ]

  static let more: [CommentModel] = [
    CommentModel(
      id: 1_004,
      authorID: 14,
      authorName: "迟到的观众",
      authorAvatarURL: avatars[3],
      content: "第二页的评论，用来预览滚动加载。",
      publishedAt: .now.addingTimeInterval(-3_600 * 48),
      likeCount: 1,
      replyCount: 0
    )
  ]

  static let nested: [CommentModel] = [
    CommentModel(
      id: 2_001,
      authorID: 13,
      authorName: "夜航船",
      authorAvatarURL: avatars[2],
      content: "同意，后半段值得反复看。",
      publishedAt: .now.addingTimeInterval(-1_800),
      likeCount: 12,
      replyCount: 0,
      isLiked: false,
      rootID: 1_001,
      parentID: 1_001
    ),
    CommentModel(
      id: 2_002,
      authorID: 11,
      authorName: "阿凉",
      authorAvatarURL: avatars[0],
      content: "回复 @夜航船 : 谢谢补充！",
      publishedAt: .now.addingTimeInterval(-900),
      likeCount: 1,
      replyCount: 0,
      isLiked: false,
      rootID: 1_001,
      parentID: 2_001
    ),
  ]

  static func model(
    signedIn: Bool = true, empty: Bool = false, failing: Bool = false
  ) -> CommentsModel {
    CommentsModel(
      oid: 1,
      type: 1,
      service: PreviewCommentService(empty: empty, failing: failing),
      isSignedIn: signedIn
    )
  }
}

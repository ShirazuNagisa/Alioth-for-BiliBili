import Foundation

/// 评论行。
public struct CommentModel: Identifiable, Hashable, Sendable {
  /// rpid。
  public let id: Int64
  public let authorID: Int64?
  public let authorName: String
  public let authorAvatarURL: URL?
  public let content: String
  public let publishedAt: Date?
  /// 点赞数 / 状态在本地做乐观更新，所以是 `var`。
  public var likeCount: Int
  public let replyCount: Int
  /// nil 表示来源没给（Web 路径恒为空）。
  public var isLiked: Bool?
  /// 楼中楼的一级评论 rpid；一级评论自身为 nil。
  public let rootID: Int64?
  public let parentID: Int64?

  public init(
    id: Int64, authorID: Int64? = nil, authorName: String, authorAvatarURL: URL? = nil,
    content: String, publishedAt: Date? = nil, likeCount: Int = 0, replyCount: Int = 0,
    isLiked: Bool? = nil, rootID: Int64? = nil, parentID: Int64? = nil
  ) {
    self.id = id
    self.authorID = authorID
    self.authorName = authorName
    self.authorAvatarURL = authorAvatarURL
    self.content = content
    self.publishedAt = publishedAt
    self.likeCount = likeCount
    self.replyCount = replyCount
    self.isLiked = isLiked
    self.rootID = rootID
    self.parentID = parentID
  }
}

public enum CommentSort: Sendable, Hashable {
  case hot
  case latest
}

public struct CommentPage: Sendable, Equatable {
  public let items: [CommentModel]
  /// 服务端游标，**原样回传**，不要自增构造；nil 表示没有下一页。
  public let nextCursor: String?
  public let total: Int?

  public init(items: [CommentModel], nextCursor: String? = nil, total: Int? = nil) {
    self.items = items
    self.nextCursor = nextCursor
    self.total = total
  }
}

/// 评论服务。实现方包内核 `BiliAPI.replies` / `sendReply` / `replyAction`。
///
/// `type`：视频评论为 1，动态评论为 17。视频的 `oid` 是 **aid**，不是 bvid。
@MainActor
public protocol CommentService: AnyObject {
  func comments(oid: Int64, type: Int, sort: CommentSort, cursor: String?) async throws -> CommentPage
  /// 楼中楼，`root` 是一级评论的 rpid。
  func replies(oid: Int64, type: Int, root: Int64, cursor: String?) async throws -> CommentPage
  /// 发送评论 / 回复。回复楼中楼时 `root` 与 `parent` 必须同时给；
  /// `targetName` 用于内核拼「回复 @某人」前缀，一级评论传 nil。
  func send(
    oid: Int64, type: Int, root: Int64?, parent: Int64?, text: String, targetName: String?,
    share: Bool
  ) async throws
  func setLike(oid: Int64, type: Int, rpid: Int64, on: Bool) async throws
}

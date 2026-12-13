import AliothDesignSystem
import Foundation

/// 契约 `CommentService` 的内核适配。
///
/// 读取一律按游客口径（`expectedViewer: nil`）：未登录时传 owner 会让内核抛「账号已切换」。
/// 发送与点赞才要求主账号；未登录直接抛 `ServiceError`，由界面呈现错误。
@MainActor
final class CommentServiceAdapter: CommentService {
  func comments(oid: Int64, type: Int, sort: CommentSort, cursor: String?) async throws
    -> CommentPage
  {
    try await BiliAPI.shared.commentServicePage(
      oid: oid, type: type, root: nil, sort: Self.rawSort(sort), cursor: cursor)
  }

  func replies(oid: Int64, type: Int, root: Int64, cursor: String?) async throws -> CommentPage {
    // 楼中楼接口不使用排序参数，传内核的时间序占位即可。
    try await BiliAPI.shared.commentServicePage(
      oid: oid, type: type, root: root, sort: ReplySort.time.rawValue, cursor: cursor)
  }

  func send(
    oid: Int64, type: Int, root: Int64?, parent: Int64?, text: String, targetName: String?,
    share: Bool
  ) async throws {
    let owner = try await requireOwner()
    guard
      let address = ReplyComposeAddress(
        owner: owner, oid: oid, type: type, root: root, parent: parent)
    else {
      throw ServiceError(String(localized: "无法发送这条回复"))
    }
    _ = try await BiliAPI.shared.sendReply(
      address, text: text, share: share, targetName: targetName, owner: owner)
  }

  func setLike(oid: Int64, type: Int, rpid: Int64, on: Bool) async throws {
    let owner = try await requireOwner()
    try await BiliAPI.shared.replyAction(
      oid: oid, type: type, rpid: rpid, kind: .like, on: on, owner: owner)
  }

  // MARK: - 私有

  private func requireOwner() async throws -> String {
    guard let id = try await AccountJar.shared.current(.role(.main))?.id else {
      throw ServiceError(String(localized: "请先登录"))
    }
    return id
  }

  private static func rawSort(_ sort: CommentSort) -> Int {
    switch sort {
    case .hot: return ReplySort.hot.rawValue
    case .latest: return ReplySort.time.rawValue
    }
  }
}

// 在 `BiliAPI` 的 actor 隔离内完成 `Page<Reply>` → `CommentPage` 的映射。
// `Page<Reply>` 不是 Sendable，直接把内核结果带出 actor 会触发并发警告；
// 这里只在 actor 内消费它，跨边界返回的是 Sendable 的 `CommentPage`。
extension BiliAPI {
  fileprivate func commentServicePage(
    oid: Int64, type: Int, root: Int64?, sort: Int, cursor: String?
  ) async throws -> CommentPage {
    let page = try await replies(
      oid: oid, type: type, root: root, sort: sort, cursor: cursor, expectedViewer: nil)
    return CommentPage(
      items: page.items.map(Self.comment),
      nextCursor: page.next,
      total: page.reportedTotal
    )
  }

  private static func comment(_ reply: Reply) -> CommentModel {
    CommentModel(
      id: reply.rpid,
      authorID: reply.mid,
      // 内核在个别接口不回 member；不编造昵称，交给界面显示空串（行内仍有头像兜底）。
      authorName: reply.member?.uname ?? "",
      authorAvatarURL: reply.member?.avatar.flatMap(httpsURL),
      content: reply.content.message,
      publishedAt: reply.ctime.map { Date(timeIntervalSince1970: $0) },
      likeCount: reply.like ?? 0,
      replyCount: reply.rcount ?? 0,
      // `action` 缺失表示来源没给状态，不能当成「未点赞」。
      isLiked: reply.action.map { $0 == 1 },
      // `rootID` 在内核里是 private；`threadRoot` 对一级评论回落到自身 rpid。
      rootID: reply.threadRoot == reply.rpid ? nil : reply.threadRoot,
      parentID: reply.parent
    )
  }
}

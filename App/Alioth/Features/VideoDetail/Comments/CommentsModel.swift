import AliothDesignSystem
import Foundation
import Observation

/// 评论列表状态机。只依赖契约 `CommentService`，`#Preview` 可用 mock 完全脱离内核。
///
/// 同一个类型既负责一级评论（`root == nil`），也负责楼中楼（`root != nil`）：
/// 楼中楼只换读取接口与发送时的 `root`/`parent`，分页与乐观更新逻辑完全复用。
@MainActor
@Observable
final class CommentsModel {
  @ObservationIgnored private let service: any CommentService
  @ObservationIgnored let oid: Int64
  @ObservationIgnored let type: Int
  @ObservationIgnored private let root: Int64?
  /// 登录状态；详情页在账号变化时更新它（模型本身不监听账号）。
  var isSignedIn: Bool

  var sort: CommentSort = .hot
  var draft = ""
  /// 非 nil 时输入条显示「回复 @xxx」。
  var replyTarget: CommentModel?

  private(set) var items: [CommentModel] = []
  private(set) var isLoading = false
  private(set) var isLoadingMore = false
  private(set) var isFinished = false
  private(set) var isSending = false
  private(set) var errorMessage: String?
  /// 最近一次错误是否来自分页读取；界面据此区分「加载失败」与「操作失败」。
  private(set) var isLoadFailure = false

  private var cursor: String?
  private var hasLoaded = false
  /// 换排序 / 刷新会开启新一代请求，旧请求回来时只丢弃、不覆盖新结果。
  private var requestGeneration = 0
  /// 同一条评论的点赞请求未回来前忽略重复点击，保证回滚一定落在原状态上。
  private var likesInFlight: Set<Int64> = []

  init(oid: Int64, type: Int, service: any CommentService, isSignedIn: Bool) {
    self.oid = oid
    self.type = type
    self.service = service
    self.isSignedIn = isSignedIn
    self.root = nil
  }

  private init(
    oid: Int64, type: Int, root: Int64, service: any CommentService, isSignedIn: Bool
  ) {
    self.oid = oid
    self.type = type
    self.service = service
    self.isSignedIn = isSignedIn
    self.root = root
  }

  /// 楼中楼 sheet 用：同一份 oid/type/service 只拉 `replies`。
  func makeRepliesModel(root: Int64) -> CommentsModel {
    CommentsModel(oid: oid, type: type, root: root, service: service, isSignedIn: isSignedIn)
  }

  // MARK: - 加载

  /// 首次加载（已加载过就不重复拉）。失败后由错误态的「重试」走 `refresh()`。
  func loadFirst() async {
    guard !hasLoaded, !isLoading else { return }
    await load(reset: true)
  }

  /// 下拉刷新 / 错误重试：强制重拉第一页。
  func refresh() async {
    await load(reset: true)
  }

  /// 滚到底追加下一页。
  func loadMore() async {
    guard hasLoaded, !isLoading, !isLoadingMore, !isFinished, cursor != nil else { return }
    await load(reset: false)
  }

  /// 切换排序。清空游标并重拉第一页；同值不重复请求。
  func changeSort(_ sort: CommentSort) async {
    guard sort != self.sort else { return }
    self.sort = sort
    await load(reset: true)
  }

  // MARK: - 发送

  /// 发送评论 / 回复。成功后清空草稿与回复目标，并刷新第一页。
  func send() async {
    let text = draft.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !text.isEmpty, !isSending else { return }
    guard isSignedIn else {
      errorMessage = String(localized: "请先登录")
      isLoadFailure = false
      return
    }

    let target = replyTarget
    let addressRoot: Int64?
    let addressParent: Int64?
    let targetName: String?

    if let root {
      // 楼中楼里发新回复：root 与 parent 都是这条一级评论；
      // 点某条子回复：parent 换成它的 rpid，内核会拼「回复 @某人」前缀。
      addressRoot = root
      addressParent = target?.id ?? root
      targetName = target == nil ? nil : target?.authorName
    } else if let target {
      // 一级评论下的回复：root 与 parent 同时给。
      addressRoot = target.rootID ?? target.id
      addressParent = target.id
      // 直接回复一级评论时 root == parent，内核不会拼前缀，传 nil 更符合语义。
      targetName = target.rootID == nil ? nil : target.authorName
    } else {
      addressRoot = nil
      addressParent = nil
      targetName = nil
    }

    isSending = true
    errorMessage = nil
    isLoadFailure = false
    defer { isSending = false }

    do {
      try await service.send(
        oid: oid, type: type, root: addressRoot, parent: addressParent, text: text,
        targetName: targetName, share: false)
      draft = ""
      replyTarget = nil
      await load(reset: true)
    } catch {
      errorMessage = error.localizedDescription
      isLoadFailure = false
    }
  }

  // MARK: - 点赞

  /// 乐观更新；失败回滚到点击前的快照。重复点击在请求完成前忽略。
  func setLike(_ comment: CommentModel, on: Bool) async {
    guard let index = items.firstIndex(where: { $0.id == comment.id }) else { return }
    guard items[index].isLiked != on, !likesInFlight.contains(comment.id) else { return }

    let previous = items[index]
    _ = likesInFlight.insert(comment.id)
    items[index].isLiked = on
    items[index].likeCount = max(0, items[index].likeCount + (on ? 1 : -1))
    defer { likesInFlight.remove(comment.id) }

    do {
      try await service.setLike(oid: oid, type: type, rpid: comment.id, on: on)
    } catch {
      if let current = items.firstIndex(where: { $0.id == comment.id }) {
        items[current] = previous
      }
      errorMessage = error.localizedDescription
      isLoadFailure = false
    }
  }

  // MARK: - 视图辅助

  /// 点「回复」：只设目标，聚焦交给输入条自己处理。
  func beginReply(to comment: CommentModel) {
    replyTarget = comment
  }

  func clearError() {
    errorMessage = nil
    isLoadFailure = false
  }

  // MARK: - 私有

  private func load(reset: Bool) async {
    if !reset {
      guard hasLoaded, !isLoading, !isLoadingMore, !isFinished, cursor != nil else { return }
    }

    requestGeneration &+= 1
    let generation = requestGeneration
    if reset {
      isLoading = true
      errorMessage = nil
      isLoadFailure = false
    } else {
      isLoadingMore = true
    }

    defer {
      if generation == requestGeneration {
        isLoading = false
        isLoadingMore = false
      }
    }

    do {
      let page: CommentPage
      if reset {
        page = try await fetch(cursor: nil)
      } else {
        guard let cursor else { return }
        page = try await fetch(cursor: cursor)
      }
      guard generation == requestGeneration else { return }
      apply(page, reset: reset)
    } catch {
      guard generation == requestGeneration else { return }
      errorMessage = error.localizedDescription
      isLoadFailure = true
    }
  }

  private func fetch(cursor: String?) async throws -> CommentPage {
    if let root {
      return try await service.replies(oid: oid, type: type, root: root, cursor: cursor)
    }
    return try await service.comments(oid: oid, type: type, sort: sort, cursor: cursor)
  }

  private func apply(_ page: CommentPage, reset: Bool) {
    if reset {
      items = page.items
    } else {
      var seen = Set(items.map(\.id))
      items.append(contentsOf: page.items.filter { seen.insert($0.id).inserted })
    }
    cursor = page.nextCursor
    isFinished = page.nextCursor == nil
    hasLoaded = true
    errorMessage = nil
    isLoadFailure = false
  }
}

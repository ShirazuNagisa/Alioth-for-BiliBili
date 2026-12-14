import AliothDesignSystem
import Foundation
import Observation

/// 动态页状态机。只依赖契约 `DynamicService`，因此 `#Preview` 可以用 mock 完全脱离内核。
///
/// 分页口径：服务端 `offset` 由 `loadedUser` 这个账号自己的请求链持有，
/// 每次请求都把当前 UID 传给服务层二次校验；账号切换时清空列表并作废在途请求。
@MainActor
@Observable
final class DynamicsViewModel {
  @ObservationIgnored private let service: any DynamicService

  private(set) var items: [DynamicCardModel] = []
  private(set) var isLoading = false
  private(set) var isLoadingMore = false
  private(set) var isFinished = false
  private(set) var errorMessage: String?
  /// 最近一次失败发生在第一页（刷新 / 首拉）；列表非空时界面据此决定 footer 的「重试」动作。
  private(set) var isLoadFailure = false
  /// 内核判定未登录 / 账号已切换：界面改为登录引导，不再展示列表。
  private(set) var requiresSignIn = false
  /// 已经成功拉到过至少一页；首屏未加载时铺骨架。
  private(set) var hasLoaded = false

  /// 当前列表归属的账号，换账号必须先清空。
  private var loadedUser: String?
  /// 服务端游标，**原样回传**，不要自增构造。
  private var offset: String?
  /// 换账号 / 刷新会开启新一代请求，旧请求回来时只丢弃、不覆盖新结果。
  private var generation = 0

  init(service: any DynamicService) {
    self.service = service
  }

  // MARK: - 加载

  /// 进入页面 / 账号变化时调用。同一个账号只自动拉一次，失败后由「重试」走 `refresh`。
  func load(user: String?) async {
    guard let user else {
      reset()
      return
    }
    if loadedUser != user { reset(keepingUser: user) }
    guard !hasLoaded, !isLoading else { return }
    await fetch(reset: true, user: user)
  }

  /// 下拉刷新 / 错误重试：强制重拉第一页。
  func refresh(user: String?) async {
    guard let user else {
      reset()
      return
    }
    if loadedUser != user { reset(keepingUser: user) }
    await fetch(reset: true, user: user)
  }

  /// 滚动到底追加下一页。游标为 nil（已到末页）时不发请求。
  func loadMore(user: String?) async {
    guard let user, loadedUser == user, hasLoaded, !isLoading, !isLoadingMore, !isFinished,
      offset != nil
    else { return }
    await fetch(reset: false, user: user)
  }

  /// 退出登录 / 回到游客态：清空列表与游标。
  func reset() {
    reset(keepingUser: nil)
  }

  // MARK: - 私有

  private func reset(keepingUser user: String?) {
    // 递增代次：在途请求回来时代次对不上，直接丢弃，绝不覆盖新账号的列表。
    generation &+= 1
    items = []
    offset = nil
    isLoading = false
    isLoadingMore = false
    isFinished = false
    errorMessage = nil
    isLoadFailure = false
    requiresSignIn = false
    hasLoaded = false
    loadedUser = user
  }

  private func fetch(reset: Bool, user: String) async {
    if reset {
      generation &+= 1
      isLoading = true
      isLoadingMore = false
      errorMessage = nil
      isLoadFailure = false
    } else {
      isLoadingMore = true
    }
    let generation = self.generation
    defer {
      if generation == self.generation {
        isLoading = false
        isLoadingMore = false
      }
    }

    do {
      let page = try await service.page(offset: reset ? nil : offset, user: user)
      guard generation == self.generation else { return }
      apply(page, reset: reset, user: user)
    } catch {
      guard generation == self.generation else { return }
      fail(error, reset: reset)
    }
  }

  private func apply(_ page: DynamicPage, reset: Bool, user: String) {
    if reset {
      items = page.items
    } else {
      // 不同页之间偶尔会重复（置顶动态 / 发表新动态），按 id 去重再追加。
      var seen = Set(items.map(\.id))
      items.append(contentsOf: page.items.filter { seen.insert($0.id).inserted })
    }
    offset = page.nextOffset
    isFinished = page.nextOffset == nil
    hasLoaded = true
    loadedUser = user
    errorMessage = nil
    isLoadFailure = false
    requiresSignIn = false
  }

  private func fail(_ error: Error, reset: Bool) {
    errorMessage = message(for: error)
    isLoadFailure = reset
    guard let serviceError = error as? DynamicServiceError else { return }
    switch serviceError {
    case .notSignedIn, .accountChanged:
      // 数据不再可信：清空列表，等重新登录后整页重拉。
      items = []
      offset = nil
      isFinished = true
      hasLoaded = false
      requiresSignIn = true
    case .unavailable:
      break
    }
  }

  private func message(for error: Error) -> String {
    guard let serviceError = error as? DynamicServiceError else {
      return error.localizedDescription
    }
    switch serviceError {
    case .notSignedIn:
      return String(localized: "请先登录")
    case .accountChanged:
      return String(localized: "账号已切换，请重新登录")
    case .unavailable(let text):
      return text
    }
  }
}

import AliothDesignSystem
import Foundation
import Observation

/// 搜索页状态机。
///
/// 只依赖契约 `SearchService`，因此 `#Preview` 可以用 mock 完全脱离内核。
///
/// 状态流转：
/// 1. 空态（`keyword` 为空）：默认词 / 历史 / 热搜，输入时只显示建议词；
/// 2. 提交后 `keyword` 非空：第一页加载（骨架）→ 结果 / 空结果 / 错误；
/// 3. 滚到底 `loadMore` 追加下一页，直到 `nextPage == nil`。
///
/// 所有请求都用 `generation` 做代际校验：换词、换域、改筛选时旧请求的响应
/// 直接丢弃，避免慢请求覆盖新结果。
@MainActor
@Observable
final class SearchViewModel {
  @ObservationIgnored private let service: any SearchService

  /// 搜索框文字（`.searchable` 绑定）。
  var query = ""
  /// 已提交的搜索词；空串表示还没搜过，页面显示空态。
  private(set) var keyword = ""
  private(set) var scope: SearchScope = .mixed
  private(set) var filters = SearchFilters()

  private(set) var items: [SearchResultItem] = []
  private(set) var nextPage: Int?
  private(set) var total: Int?
  private(set) var isLoading = false
  private(set) var isLoadingMore = false
  private(set) var isFinished = false
  private(set) var hasSearched = false
  /// 搜索失败。首屏失败时整页呈现，翻页失败时只在底部提示。
  private(set) var error: SearchFailure?

  private(set) var suggestions: [String] = []
  private(set) var history: [String] = []
  private(set) var trends: [SearchTrend] = []
  private(set) var defaultWord: String?
  private(set) var isBootstrapping = false
  /// 历史写入失败的提示；`nil` 表示没有错误。
  var historyIssue: String?

  private var hasBootstrapped = false
  /// 请求代际：每次重新搜索 +1。
  private var generation = 0
  /// 分页去重：综合结果可能跨页重复。
  private var seenIDs: Set<String> = []

  init(service: any SearchService) {
    self.service = service
  }

  // MARK: - 派生状态

  /// 还没提交过搜索词：显示默认词 / 历史 / 热搜。
  var isIdle: Bool { keyword.isEmpty }
  /// 只有综合 / 视频域有排序与时长筛选。
  var showsFilters: Bool { scope == .mixed || scope == .video }
  /// 首屏加载中：铺骨架，避免「空结果」先闪一下。
  var showsSkeleton: Bool { isLoading && items.isEmpty }
  /// 首屏失败：整页错误态。
  var isBlockingError: Bool { error != nil && items.isEmpty }
  /// 确实没结果（已结束且没有条目），与「首屏还在加载」区分。
  var isEmptyResult: Bool {
    hasSearched && !isLoading && !isLoadingMore && error == nil && items.isEmpty && isFinished
  }

  // MARK: - 空态

  /// 首次进页：读历史、热搜与默认词。只执行一次。
  func bootstrap() async {
    guard !hasBootstrapped else { return }
    hasBootstrapped = true
    isBootstrapping = true
    defer { isBootstrapping = false }

    // `SearchService` 是主线程隔离的非 Sendable 协议，不能用 `async let` 并发；
    // 历史是本机读取，两个网络请求各只有一次，顺序等待足够。
    history = await service.history()
    trends = await service.trends(limit: 20)
    defaultWord = await service.defaultWord()
  }

  /// 下拉刷新：空态重读历史 / 热搜，结果态重搜第一页。
  func refresh() async {
    guard !keyword.isEmpty else {
      await reloadIdle()
      return
    }
    guard let request = beginSearch(clearingResults: false) else { return }
    await fetchFirstPage(request)
  }

  private func reloadIdle() async {
    history = await service.history()
    trends = await service.trends(limit: 20)
    defaultWord = await service.defaultWord()
  }

  // MARK: - 建议词

  /// 输入防抖。视图用 `.task(id: query)` 调用，每次输入会取消上一次。
  func loadSuggestions() async {
    let term = query.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !term.isEmpty, term != keyword else {
      suggestions = []
      return
    }
    do {
      try await Task.sleep(for: .milliseconds(300))
    } catch {
      return
    }
    guard !Task.isCancelled else { return }
    let result = await service.suggestions(term)
    guard !Task.isCancelled,
      query.trimmingCharacters(in: .whitespacesAndNewlines) == term
    else { return }
    suggestions = result
  }

  // MARK: - 提交

  /// 提交搜索。`term` 为空时取搜索框文字；建议词 / 历史 / 热搜都走这里。
  func submit(_ term: String? = nil) {
    let raw = (term ?? query).trimmingCharacters(in: .whitespacesAndNewlines)
    guard !raw.isEmpty else { return }
    query = raw
    keyword = raw
    suggestions = []
    // 历史写回内核队列；失败回调只提示，不影响搜索本身。
    writeHistory(.record(raw))
    reload()
  }

  /// 清空搜索框后回到空态（系统搜索框的清除按钮会触发）。
  func cancelSearch() {
    query = ""
    keyword = ""
    suggestions = []
    generation += 1
    items = []
    seenIDs = []
    nextPage = nil
    total = nil
    isFinished = false
    hasSearched = false
    isLoading = false
    isLoadingMore = false
    error = nil
  }

  // MARK: - 域与筛选

  func setScope(_ next: SearchScope) {
    guard next != scope else { return }
    scope = next
    // 内核综合搜索第一页走 all/v2，筛选不生效；回到综合时清掉筛选，
    // 避免界面显示着筛选、结果却是未筛选的。
    if next == .mixed, filters.isActive { filters = SearchFilters() }
    reload()
  }

  func setOrder(_ next: SearchOrder) {
    guard next != filters.order else { return }
    filters.order = next
    promoteFilteredMixed()
    reload()
  }

  func setDuration(_ next: SearchDuration) {
    guard next != filters.duration else { return }
    filters.duration = next
    promoteFilteredMixed()
    reload()
  }

  func resetFilters() {
    guard filters.isActive else { return }
    filters = SearchFilters()
    reload()
  }

  /// 内核综合搜索第一页走 `all/v2`，筛选参数要到第 2 页才生效；
  /// 与原版一致：一旦带筛选就把域切到「视频」，保证第一页就是筛选结果。
  private func promoteFilteredMixed() {
    if scope == .mixed, filters.isActive { scope = .video }
  }

  private var activeFilters: SearchFilters {
    showsFilters ? filters : SearchFilters()
  }

  // MARK: - 分页

  /// 滚动到底追加下一页。`onAppear` 会在同一帧触发多次，用 `isLoadingMore` 防重。
  func loadMore() async {
    guard !keyword.isEmpty, !isLoading, !isLoadingMore, !isFinished else { return }
    guard let page = nextPage else { return }

    let token = generation
    let term = keyword
    let scope = scope
    let filters = activeFilters
    isLoadingMore = true
    defer { isLoadingMore = false }

    do {
      let result = try await service.search(
        term: term, scope: scope, page: page, filters: filters)
      guard token == generation else { return }
      apply(result, appending: true)
    } catch {
      guard token == generation else { return }
      // 已加载的结果保留：底部给重试，不把整页打成错误。
      self.error = Self.failure(error)
    }
  }

  /// 底部 / 整页错误的重试入口。
  func retry() {
    if items.isEmpty {
      reload()
    } else {
      Task { await loadMore() }
    }
  }

  // MARK: - 历史

  func removeHistory(_ term: String) {
    writeHistory(.remove(term))
  }

  func clearHistory() {
    writeHistory(.clear)
  }

  func clearHistoryIssue() { historyIssue = nil }

  // MARK: - 导航

  /// 结果对应的类型化路由；返回 nil 表示不可 push（外链或没有路由）。
  func route(for item: SearchResultItem) -> Route? {
    switch item {
    case .video(_, let card):
      guard VideoCardMapper.opensVideoDetail(bvid: card.bvid) else { return nil }
      return .video(bvid: card.bvid, cid: card.cid)
    case .person(let person):
      return person.mid > 0 ? .creator(mid: person.mid) : nil
    case .link(let link):
      switch link.kind {
      case .season(let id):
        return id > 0 ? .season(id: id) : nil
      case .room(let id):
        return id > 0 ? .live(roomID: id) : nil
      case .creator(let mid):
        return mid > 0 ? .creator(mid: mid) : nil
      case .video(let bvid, let cid):
        guard VideoCardMapper.opensVideoDetail(bvid: bvid) else { return nil }
        return .video(bvid: bvid, cid: cid)
      case .article, .web, .unsupported:
        return nil
      }
    }
  }

  /// 需要交给系统浏览器 / `Link` 的结果（专栏与外链）。
  func webURL(for item: SearchResultItem) -> URL? {
    guard case .link(let link) = item else { return nil }
    switch link.kind {
    case .article(let id):
      return URL(string: "https://www.bilibili.com/read/cv\(id)")
    case .web(let url):
      return url
    default:
      return nil
    }
  }

  // MARK: - 私有：请求生命周期

  private struct SearchRequest {
    let token: Int
    let term: String
    let scope: SearchScope
    let filters: SearchFilters
  }

  /// 同步作废旧请求、进入加载态，并返回本次请求参数。
  ///
  /// - Parameter clearingResults: 换词 / 换域 / 改筛选时为 true（立即回骨架）；
  ///   下拉刷新传 false，保留旧结果直到新页回来，避免闪屏。
  private func beginSearch(clearingResults: Bool) -> SearchRequest? {
    guard !keyword.isEmpty else { return nil }
    generation += 1
    isLoading = true
    isLoadingMore = false
    error = nil
    hasSearched = true
    seenIDs = []
    if clearingResults {
      items = []
      nextPage = nil
      total = nil
      isFinished = false
    }
    return SearchRequest(token: generation, term: keyword, scope: scope, filters: activeFilters)
  }

  /// 同步进入加载态并发起第一页；按钮 / 菜单动作走这里，不等待。
  private func reload() {
    guard let request = beginSearch(clearingResults: true) else { return }
    Task { await fetchFirstPage(request) }
  }

  private func fetchFirstPage(_ request: SearchRequest) async {
    defer { if request.token == generation { isLoading = false } }
    do {
      let page = try await service.search(
        term: request.term, scope: request.scope, page: 1, filters: request.filters)
      guard request.token == generation else { return }
      apply(page, appending: false)
    } catch {
      guard request.token == generation else { return }
      self.error = Self.failure(error)
      isFinished = true
    }
  }

  private func apply(_ page: SearchPage, appending: Bool) {
    let fresh = page.items.filter { seenIDs.insert($0.id).inserted }
    if appending {
      items.append(contentsOf: fresh)
    } else {
      items = fresh
    }
    nextPage = page.nextPage
    total = page.total
    isFinished = page.nextPage == nil
    error = nil
    hasSearched = true
  }

  private func writeHistory(_ change: SearchHistoryChange) {
    switch change {
    case .record(let term):
      // 先本地投影，历史区立刻更新；内核写队列成功后是同一份结果。
      history = Array(([term] + history.filter { $0 != term }).prefix(20))
    case .remove(let term):
      history.removeAll { $0 == term }
    case .clear:
      history = []
    }
    service.writeHistory(change) { [weak self] message in
      self?.historyIssue = message
    }
  }

  private static func failure(_ error: Error) -> SearchFailure {
    if let failure = error as? SearchFailure { return failure }
    return SearchFailure(message: error.localizedDescription)
  }
}

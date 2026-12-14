import AliothDesignSystem
import Foundation
import Observation

/// 媒体库列表状态机。只依赖契约 `LibraryService`，`#Preview` 可以用 mock 完全脱离内核。
///
/// 分页语义与内核一致：第一页游标为 nil，之后原样回传 `nextCursor`；
/// 下拉刷新会开启新一代请求，旧请求回来时只丢弃、不覆盖新结果。
@MainActor
@Observable
final class LibraryViewModel {
  @ObservationIgnored private let service: any LibraryService
  /// 五入口之一；收藏夹内页时为 nil。
  @ObservationIgnored private let section: LibrarySection?
  /// 收藏夹 id；入口列表时为 nil。
  @ObservationIgnored private let folderID: Int64?

  private(set) var items: [LibraryRowModel] = []
  private(set) var isLoading = false
  private(set) var isLoadingMore = false
  private(set) var isFinished = false
  /// 已经完成过一次加载尝试；首屏未加载时铺加载态。
  private(set) var hasLoaded = false
  private(set) var errorMessage: String?

  private var cursor: String?
  private var requestGeneration = 0

  init(section: LibrarySection, service: any LibraryService) {
    self.section = section
    self.folderID = nil
    self.service = service
  }

  init(folderID: Int64, service: any LibraryService) {
    self.section = nil
    self.folderID = folderID
    self.service = service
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

  /// 滚动到底追加下一页。
  func loadMore() async {
    guard hasLoaded, !isLoading, !isLoadingMore, !isFinished, cursor != nil else { return }
    await load(reset: false)
  }

  /// 账号变化（登录 / 切换）后重新开始，避免把上一个账号的列表留在屏幕上。
  func reloadForAccount() async {
    reset()
    await load(reset: true)
  }

  /// 清空当前内容与游标；在途请求回来后会被代次检查丢弃。
  func reset() {
    requestGeneration &+= 1
    items = []
    cursor = nil
    isLoading = false
    isLoadingMore = false
    isFinished = false
    hasLoaded = false
    errorMessage = nil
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
      let page = try await fetch(cursor: reset ? nil : cursor)
      guard generation == requestGeneration else { return }
      apply(page, reset: reset)
    } catch {
      guard generation == requestGeneration else { return }
      errorMessage = error.localizedDescription
      // 失败也算「尝试过」，把首屏加载态换成错误态。
      hasLoaded = true
    }
  }

  private func fetch(cursor: String?) async throws -> LibraryPage {
    if let section {
      return try await service.page(section: section, cursor: cursor)
    }
    guard let folderID else { return .empty }
    return try await service.folder(id: folderID, cursor: cursor)
  }

  private func apply(_ page: LibraryPage, reset: Bool) {
    let previousCursor = cursor
    if reset {
      items = page.items
    } else {
      // 内核分页偶尔会重复上一页尾部，按 id 去重后再追加。
      var seen = Set(items.map(\.id))
      items.append(contentsOf: page.items.filter { seen.insert($0.id).inserted })
    }

    cursor = page.nextCursor
    // 游标没有前进说明服务端在重复同一页，直接收尾，避免无限翻页。
    if !reset, let next = page.nextCursor, next == previousCursor {
      cursor = nil
    }
    isFinished = cursor == nil
    hasLoaded = true
    errorMessage = nil
  }
}

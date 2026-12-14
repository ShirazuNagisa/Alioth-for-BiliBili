import AliothDesignSystem
import Foundation

/// 契约 `SearchService` 的内核适配。
///
/// 账号口径：建议词 / 默认词 / 热搜 / 搜索结果在内核都走 `.recommend` 角色，
/// 游客（`nil`）同样可用；这里统一取一次身份再传进去。
/// 历史读写走内核 `SearchHistoryStore`（`@MainActor` 串行写队列），不自己碰 `UserDefaults`。
@MainActor
final class SearchServiceAdapter: SearchService {
  /// 当前搜索身份；游客返回 nil。
  private func owner() async -> String? {
    (try? await AccountJar.shared.current(.role(.recommend)))?.id
  }

  // MARK: - 空态

  func defaultWord() async -> String? {
    await BiliAPI.shared.searchDefaultWordText(owner: await owner() ?? "")
  }

  func trends(limit: Int) async -> [SearchTrend] {
    (try? await BiliAPI.shared.searchTrendList(limit: limit, owner: await owner())) ?? []
  }

  func suggestions(_ term: String) async -> [String] {
    let term = term.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !term.isEmpty else { return [] }
    return (try? await BiliAPI.shared.searchSuggestions(term, owner: await owner())) ?? []
  }

  // MARK: - 结果

  func search(
    term: String, scope: SearchScope, page: Int, filters: SearchFilters
  ) async throws -> SearchPage {
    do {
      let snapshot = try await BiliAPI.shared.searchPageSnapshot(
        term: term,
        domain: SearchMapper.domain(scope),
        page: page,
        fields: SearchMapper.fields(filters, scope: scope),
        owner: await owner())
      return SearchPage(
        items: snapshot.items, nextPage: snapshot.nextPage, total: snapshot.total)
    } catch let error as ServiceError {
      // `searchCheck` / `-352` 都带 continuation，界面据此给「去网页验证」。
      throw SearchFailure(message: error.message, continuationURL: error.continuation)
    } catch {
      throw SearchFailure(message: error.localizedDescription)
    }
  }

  // MARK: - 历史

  func history() async -> [String] {
    SearchHistoryStore.preview(await SearchHistoryStore.snapshot())
  }

  func writeHistory(
    _ change: SearchHistoryChange, failure: @escaping @MainActor (String) -> Void
  ) {
    let kernel: SearchHistoryStore.Change
    switch change {
    case .record(let term): kernel = .record(term)
    case .remove(let term): kernel = .remove(term)
    case .clear: kernel = .clear
    }
    SearchHistoryStore.enqueue(kernel) { error in
      failure(error.localizedDescription)
    }
  }
}

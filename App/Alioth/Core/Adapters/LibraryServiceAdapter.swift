import AliothDesignSystem
import Foundation

/// 契约 `LibraryService` 的内核适配。
///
/// 账号口径：历史走 `.history` 角色（内核允许记录账号与主账号不同），
/// 其余入口与收藏夹内页走主账号；未登录直接抛「请先登录」。
/// 分页游标：`nextCursor` 原样回传，只有内核需要页号时在适配层转成 `Int`。
@MainActor
final class LibraryServiceAdapter: LibraryService {
  func page(section: LibrarySection, cursor: String?) async throws -> LibraryPage {
    let owner = try await owner(for: section)
    return try await BiliAPI.shared.libraryServicePage(
      section: section, owner: owner, cursor: cursor)
  }

  func folder(id: Int64, cursor: String?) async throws -> LibraryPage {
    let owner = try await owner(for: .favorite)
    return try await BiliAPI.shared.libraryFolderServicePage(
      folder: id, owner: owner, cursor: cursor)
  }

  private func owner(for section: LibrarySection) async throws -> String {
    let use: AccountUse = section == .history ? .history : .role(.main)
    guard let id = try await AccountJar.shared.current(use)?.id else {
      throw ServiceError(String(localized: "请先登录"))
    }
    return id
  }
}

// 在 `BiliAPI` 的 actor 隔离内完成内核模型 → 展示模型的映射。
// `Page<ProfileShelfItem>` / `Page<Creator>` / `Page<FavoriteMedia>` 不是 Sendable，
// 直接把内核结果带出 actor 会触发并发警告；跨边界只返回 `LibraryPage`。
extension BiliAPI {
  fileprivate func libraryServicePage(
    section: LibrarySection, owner: String, cursor: String?
  ) async throws -> LibraryPage {
    switch section {
    case .following:
      let page = try await connections(
        uid: owner, fans: false, page: Self.pageNumber(cursor), term: "",
        order: 0, expectedAccount: owner)
      return LibraryPage(
        items: page.items.map { LibraryMapper.row($0) },
        nextCursor: page.next,
        total: nil)
    case .favorite, .history, .later, .subscribed:
      let page = try await profileShelf(Self.mineSection(section), uid: owner, cursor: cursor)
      return LibraryPage(
        items: page.items.map { LibraryMapper.row($0) },
        nextCursor: page.next,
        total: page.reportedTotal)
    }
  }

  fileprivate func libraryFolderServicePage(
    folder: Int64, owner: String, cursor: String?
  ) async throws -> LibraryPage {
    let page = try await favoriteMedia(
      folder, page: Self.pageNumber(cursor), term: "", order: .mtime, user: owner)
    return LibraryPage(
      items: page.items.map { LibraryMapper.row($0) },
      nextCursor: page.next,
      total: page.reportedTotal)
  }

  /// 游标是内核返回的页号字符串；非法值退回第一页。
  private static func pageNumber(_ cursor: String?) -> Int {
    guard let cursor, let page = Int(cursor), page > 0 else { return 1 }
    return page
  }

  private static func mineSection(_ section: LibrarySection) -> MineSection {
    switch section {
    case .favorite: return .favorite
    case .history: return .history
    case .later: return .later
    case .subscribed: return .subscribed
    case .following: return .favorite
    }
  }
}

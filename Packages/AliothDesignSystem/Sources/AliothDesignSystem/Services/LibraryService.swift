import Foundation

/// 媒体库数据源。
///
/// 实现方（App 适配层）内部包内核 `BiliAPI.profileShelf` / `connections` /
/// `favoriteMedia`：账号选择、游标原样回传与内核模型映射都留在适配层，
/// 视图只消费 `LibraryPage`。
///
/// 五个入口里 `following` 走关注列表，其余四个走内核 `MineSection`；
/// 收藏夹内页单独用 `folder(id:cursor:)`。
@MainActor
public protocol LibraryService: AnyObject {
  /// 读取一个入口的一页。
  ///
  /// - Parameter cursor: 第一页传 nil，之后原样回传上一页的 `nextCursor`。
  func page(section: LibrarySection, cursor: String?) async throws -> LibraryPage

  /// 读取收藏夹内的一页。`cursor` 语义同 `page(section:cursor:)`。
  func folder(id: Int64, cursor: String?) async throws -> LibraryPage
}

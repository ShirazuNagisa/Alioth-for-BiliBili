import Foundation

/// 根标签。五个 Tab：首页 / 动态 / 分区 / 媒体库 / 搜索。
/// 标题与 SF Symbol 由 App 层给（本地化与图标选择留在 App）。
public enum RootTab: String, Hashable, Sendable, CaseIterable {
  case home
  case dynamics
  case browse
  case library
  case search
}

/// 类型化路由。每个 Tab 一个 `NavigationStack(path:)`，destination 必须写在栈内容构建器内。
///
/// 新增路由时同时补 `navigationDestination(for:)`；iPad 阶段换成 `NavigationSplitView`
/// 时这里的类型不用改。
public enum Route: Hashable, Sendable {
  /// 视频详情。阶段 1 是占位页，阶段 2 换成完整详情页。
  case video(bvid: String, cid: Int64?)
  /// UP 主空间。
  case creator(mid: Int64)
  /// 媒体库的列表页（收藏 / 历史 / 稍后再看 / 订阅 / 关注）。
  case library(section: LibrarySection)
  /// 收藏夹内页。
  case folder(id: Int64)
  /// 番剧 / 影视详情。
  case season(id: Int64)
  /// 直播直播间。
  case live(roomID: Int64)
  /// 分区榜单（按 `rid` 取 `/x/web-interface/ranking/v2`）。
  case partition(rid: Int64, title: String)
  /// 番剧 / 影视分类索引。
  case bangumi(category: Int)
}

/// 媒体库入口。与内核 `MineSection` 的四个入口对齐，并额外提供「关注」。
public enum LibrarySection: String, CaseIterable, Identifiable, Sendable {
  case favorite
  case history
  case later
  case subscribed
  case following

  public var id: Self { self }
}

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
}

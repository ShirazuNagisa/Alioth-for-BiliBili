import Foundation

/// 动态流的一页。
public struct DynamicPage: Sendable, Equatable {
  public let items: [DynamicCardModel]
  /// 服务端游标（`offset` / `next`），**原样回传**给下一次请求；
  /// nil 表示没有下一页。不要自己自增或拼装。
  public let nextOffset: String?

  public init(items: [DynamicCardModel], nextOffset: String? = nil) {
    self.items = items
    self.nextOffset = nextOffset
  }
}

/// 动态读取的已知失败。
///
/// 设计系统不带语言相关文案：这里只表达「哪种失败」，
/// 给用户看的中文由 App 层（`DynamicsViewModel`）决定。
public enum DynamicServiceError: Error, Sendable, Equatable {
  /// 当前没有登录账号。
  case notSignedIn
  /// 页面请求时用的 UID 与账号罐里的主账号不一致（账号切换 / 凭据被替换）。
  case accountChanged
  /// 其它失败，`message` 是内核/SDK 的原文，可直接展示。
  case unavailable(String)
}

/// 动态流数据源。
///
/// 只取「关注动态」一条流（`/x/polymer/web-dynamic/v1/feed/all`，`type=all`），
/// 分页游标由服务端给、原样回传；过滤（关键词 / 挂起动态）留在内核。
@MainActor
public protocol DynamicService: AnyObject {
  /// 读取一页动态。
  ///
  /// - Parameters:
  ///   - offset: 上一页返回的 `nextOffset`；首页传 nil。
  ///   - user: 当前账号 UID，由 App 从 `AccountModel` 取。实现方必须用它校验身份，
  ///     账号不一致时抛 `.accountChanged`，避免把 A 的动态读成 B 的。
  func page(offset: String?, user: String) async throws -> DynamicPage
}

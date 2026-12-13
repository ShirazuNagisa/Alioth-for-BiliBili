import Foundation

/// 已登录账号的展示信息。
///
/// 内核 `Identity` 里没有头像昵称，由适配层从 `ProfileStore.profiles[uid]`（内核类型
/// `AccountProfile`，60 秒节流）映射而来。
///
/// 命名注意：**故意不叫 `AccountProfile`**——内核已有同名类型 `AccountProfile`
/// （`Core/Network/CollectionsAPI.swift`），App 模块同时编译内核与本包，重名会撞。
public struct AccountSummary: Sendable, Equatable {
  public let uid: String
  public let name: String
  public let avatarURL: URL?

  public init(uid: String, name: String, avatarURL: URL? = nil) {
    self.uid = uid
    self.name = name
    self.avatarURL = avatarURL
  }
}

/// 账号状态。游客与已登录是互斥的两种，视图据此决定显示内容还是登录引导。
public enum AccountStatus: Sendable, Equatable {
  case guest
  case signedIn(AccountSummary)

  public var profile: AccountSummary? {
    if case .signedIn(let profile) = self { return profile }
    return nil
  }

  public var isSignedIn: Bool { profile != nil }
}

import AliothDesignSystem
import Foundation

/// 契约 `AccountService` 的内核适配。
///
/// 状态链路：内核 `AccountContext`（钥匙串 + 激活）→ `ProfileStore`（昵称头像）→
/// 契约 `AccountSummary`。视图只认 `AccountStatus`。
@MainActor
final class AccountServiceAdapter: AccountService {
  /// 内核账号上下文：`refresh()` 同时负责把新状态交给 `ProfileStore.activate`，
  /// 账号被移除时由它清掉缓存资料。
  private let context = AccountContext()

  func status() async -> AccountStatus {
    await context.refresh()
    guard let uid = context.state.active else { return .guest }
    // 资料有 60 秒节流，登录后首次读取一定会真拉一次。
    await ProfileStore.shared.refresh(uid)
    let profile = ProfileStore.shared.profiles[uid]
    let label = context.state.accounts.first { $0.id == uid }?.label
    return .signedIn(
      AccountSummary(
        uid: uid,
        // 资料拉取失败（离线等）时退回钥匙串里的账号标签，不编造昵称。
        name: profile?.uname ?? label ?? "UID \(uid)",
        avatarURL: profile?.face.flatMap(httpsURL)
      )
    )
  }

  func signOut() async throws {
    let state = try await AccountJar.shared.state()
    guard let identity = state.accounts.first(where: { $0.id == state.active }) else { return }
    // 服务端吊销是尽力而为：失败也要把本机账号移除，否则用户无法退出。
    do {
      try await BiliAPI.shared.logout(identity: identity)
    } catch {
      // 保留本地退出的结果，不向上抛。
    }
    try await AccountJar.shared.forget(identity.id)
    await context.refresh()
  }
}

import AliothDesignSystem
import Observation
import SwiftUI

/// 账号状态模型：整个 App 唯一的一份账号状态，视图只读它。
///
/// 视图只依赖契约（`AccountService` / `LoginService` / `AccountStatus`），
/// 因此 `#Preview` 可以用 mock 完全脱离内核。
@MainActor
@Observable
final class AccountModel {
  @ObservationIgnored private let service: any AccountService
  /// 登录服务（阶段 1 只有扫码）。视图从这里取，不自己持有适配器。
  @ObservationIgnored let login: any LoginService

  private(set) var status: AccountStatus
  /// 最近一次操作失败的原因，供界面提示。
  var issue: String?

  init(
    service: any AccountService,
    login: any LoginService,
    status: AccountStatus = .guest
  ) {
    self.service = service
    self.login = login
    self.status = status
  }

  /// 真实实现：内核适配器。登录成功后由适配器回调刷新，界面无需自己再拉一次。
  convenience init() {
    let service = AccountServiceAdapter()
    let login = LoginServiceAdapter()
    self.init(service: service, login: login)
    login.onAccountChanged = { [weak self] in await self?.refresh() }
  }

  /// 重新读钥匙串与当前账号资料。
  func refresh() async {
    status = await service.status()
  }

  /// 退出登录；失败时把原因放进 `issue`，状态仍会重读一次。
  func signOut() async {
    do {
      try await service.signOut()
      issue = nil
    } catch {
      issue = error.localizedDescription
    }
    await refresh()
  }
}

// 用环境键而不是 `@Environment(AccountModel.self)`：首页等既有页面的 `#Preview`
// 没有注入账号模型，缺值时按游客处理而不是崩溃。
private struct AccountModelKey: EnvironmentKey {
  // 计算属性而不是 `static let`：`AccountModel` 是 MainActor 隔离的类型，
  // 存成全局常量在严格并发下不安全。
  static var defaultValue: AccountModel? { nil }
}

extension EnvironmentValues {
  var accountModel: AccountModel? {
    get { self[AccountModelKey.self] }
    set { self[AccountModelKey.self] = newValue }
  }
}

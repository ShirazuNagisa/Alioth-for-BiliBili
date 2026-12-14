import AliothDesignSystem
import Foundation

/// 契约 `DynamicService` 的内核适配。
///
/// 每次请求都先用账号罐确认「当前主账号 == 页面拿到的 UID」：
/// 账号切换后旧页面不该继续读到新账号的动态，直接抛 `.accountChanged` 让界面回到登录引导。
/// 内核 `dynamics(offset:author:...)` 的 `user` 也会带进 `expectedAccount`，两头都校验。
@MainActor
final class DynamicServiceAdapter: DynamicService {
  func page(offset: String?, user: String) async throws -> DynamicPage {
    let current: String?
    do {
      current = try await AccountJar.shared.current(.role(.main))?.id
    } catch {
      throw DynamicServiceError.unavailable(error.localizedDescription)
    }
    guard let current else { throw DynamicServiceError.notSignedIn }
    guard current == user else { throw DynamicServiceError.accountChanged }

    do {
      return try await BiliAPI.shared.dynamicServicePage(offset: offset, user: user)
    } catch {
      // 请求途中账号被切换时，内核会抛「账号已切换」；这里按账号罐现状判定，
      // 不靠错误文案匹配，界面据此回到登录引导。
      if let still = try? await AccountJar.shared.current(.role(.main))?.id, still != user {
        throw DynamicServiceError.accountChanged
      }
      throw DynamicServiceError.unavailable(error.localizedDescription)
    }
  }
}

// 在 `BiliAPI` 的 actor 隔离内完成 `Page<DynamicEntry>` → `DynamicPage` 的映射。
// 两个内核类型都不是 `Sendable`，直接把结果带出 actor 会触发并发警告；
// 这里只在 actor 内消费它们，跨边界返回的是 Sendable 的 `DynamicPage`。
extension BiliAPI {
  fileprivate func dynamicServicePage(offset: String?, user: String) async throws -> DynamicPage {
    let page = try await dynamics(offset: offset, user: user)
    return DynamicPage(items: page.items.map(DynamicMapper.map), nextOffset: page.next)
  }
}

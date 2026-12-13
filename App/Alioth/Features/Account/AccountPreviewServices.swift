import AliothDesignSystem
import Foundation

/// `#Preview` 用的 mock：完全不碰内核。
@MainActor
final class PreviewAccountService: AccountService {
  private var current: AccountStatus

  init(_ status: AccountStatus) {
    current = status
  }

  func status() async -> AccountStatus { current }

  func signOut() async throws { current = .guest }
}

/// `#Preview` 用的 mock：返回一个固定二维码，轮询永远停在「等待扫码」。
@MainActor
final class PreviewLoginService: LoginService {
  private var pending: QRLoginTicket?

  func startQR() async throws -> QRLoginTicket {
    let ticket = QRLoginTicket(
      url: URL(string: "https://passport.bilibili.com/qrcode/h5/login?oauthKey=preview")!,
      key: "preview-key",
      expiresAt: Date().addingTimeInterval(180)
    )
    pending = ticket
    return ticket
  }

  func pollQR(_ ticket: QRLoginTicket) async throws -> QRLoginProgress {
    pending == ticket ? .waiting : .expired
  }
}

extension AccountModel {
  /// 预览用：mock 服务 + 直接给定初始状态。
  static func preview(_ status: AccountStatus = .guest) -> AccountModel {
    AccountModel(
      service: PreviewAccountService(status),
      login: PreviewLoginService(),
      status: status
    )
  }
}

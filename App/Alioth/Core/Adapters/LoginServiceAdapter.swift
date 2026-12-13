import AliothDesignSystem
import Foundation

/// 契约 `LoginService` 的内核适配（阶段 1 只有扫码）。
///
/// `qrcode_key` 的回传方式：契约 `QRLoginTicket` 只带 `url` + `key`，而内核
/// `QRPassport.poll` 收的是内核 `Ticket`。这里记住生成时的内核票据，轮询时按
/// `key` 匹配后原样回传；票据对不上（例如视图换了票据）就用契约票据重建一个内核
/// 票据——内核轮询只读 `qrcode_key`，所以 `key` 永远按调用方给的值原样回传。
@MainActor
final class LoginServiceAdapter: LoginService {
  /// 登录成功后回调，由 `AccountModel` 注入用来刷新账号状态。
  var onAccountChanged: (@MainActor () async -> Void)?

  /// 复用同一个 actor 实例：每个实例自带一条 `URLSession`，每次轮询新建会反复建连。
  private let passport = QRPassport()
  /// 最近一次生成的内核票据。
  private var generated: QRPassport.Ticket?

  func startQR() async throws -> QRLoginTicket {
    let ticket = try await passport.generate()
    generated = ticket
    guard let url = URL(string: ticket.url) else {
      throw ServiceError(String(localized: "二维码链接无效"))
    }
    return QRLoginTicket(
      url: url,
      key: ticket.qrcode_key,
      expiresAt: Date().addingTimeInterval(180)
    )
  }

  func pollQR(_ ticket: QRLoginTicket) async throws -> QRLoginProgress {
    let kernel: QRPassport.Ticket
    if let generated, generated.qrcode_key == ticket.key {
      kernel = generated
    } else {
      kernel = QRPassport.Ticket(url: ticket.url.absoluteString, qrcode_key: ticket.key)
    }

    let (code, cookies) = try await passport.poll(kernel)
    switch code {
    case 0:
      // 登录成功：校验凭据 → 写入钥匙串 → 刷新账号状态，视图才会看到新头像。
      let verified = try await WebLoginIdentity.verify(cookies)
      try await AccountJar.shared.add(verified.cookies, label: verified.name)
      generated = nil
      await onAccountChanged?()
      return .confirmed
    case 86090:
      return .scanned
    case 86101:
      return .waiting
    case 86038:
      return .expired
    default:
      return .failed(String(localized: "登录失败"))
    }
  }
}

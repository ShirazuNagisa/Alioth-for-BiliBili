import Foundation

/// 账号状态服务。
///
/// 实现方包内核 `AccountContext` / `AccountJar`：读钥匙串、激活当前账号、
/// 切换与登出。登录成功后必须刷新本服务，视图只认 `AccountStatus`。
@MainActor
public protocol AccountService: AnyObject {
  /// 读钥匙串并激活当前账号（游客返回 `.guest`）。
  func status() async -> AccountStatus
  /// 退出当前账号并清理会话。
  func signOut() async throws
}

/// 扫码登录的二维码内容。
public struct QRLoginTicket: Sendable, Equatable {
  /// 二维码里编码的链接，由视图层用 CoreImage 生成二维码图片。
  public let url: URL
  /// 服务端下发的 `qrcode_key`，**轮询必须原样回传**（内核 `QRPassport.Ticket.qrcode_key`）。
  public let key: String
  public let expiresAt: Date?

  public init(url: URL, key: String, expiresAt: Date? = nil) {
    self.url = url
    self.key = key
    self.expiresAt = expiresAt
  }
}

/// 单次轮询的结果。
public enum QRLoginProgress: Sendable, Equatable {
  /// 已生成二维码，等待扫码。
  case waiting
  /// 已扫码，等待手机端确认。
  case scanned
  /// 登录成功；此时适配层**已经**把账号写入钥匙串并刷新 `AccountService`。
  case confirmed
  /// 二维码过期，需要重新生成。
  case expired
  case failed(String)
}

/// 登录服务。阶段 1 只做扫码（登录页只有一个主按钮）；
/// 密码 / 短信 / 风险验证在后续阶段接入。
@MainActor
public protocol LoginService: AnyObject {
  /// 生成二维码。
  func startQR() async throws -> QRLoginTicket
  /// 轮询一次。调用方负责节奏（例如每 2 秒一次）与取消。
  func pollQR(_ ticket: QRLoginTicket) async throws -> QRLoginProgress
}

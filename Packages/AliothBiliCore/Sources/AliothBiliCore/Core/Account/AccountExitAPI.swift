import Foundation

// Kernel addition (missing-capabilities §2.9), modeled on upstream
// Settings/SettingsAccountActions.swift:139-153 (revokeRemote).
// This revokes the server session only; local removal is AccountJar.forget.

extension BiliAPI {
  /// Revoke one identity's server-side session (logout).
  func logout(identity: Identity) async throws {
    guard let csrf = identity.csrf else { throw ServiceError("登录信息不完整") }
    let req = try AccountExitRequest.make(header: identity.header, csrf: csrf)
    let config = URLSessionConfiguration.ephemeral
    let proxy = APIProxy.current()
    proxy.apply(to: config)
    config.httpShouldSetCookies = false
    config.httpCookieStorage = nil
    config.urlCache = nil
    let session = URLSession(
      configuration: config, delegate: APIRedirectPolicy(), delegateQueue: nil)
    defer { session.invalidateAndCancel() }
    let (bytes, response) = try await BiliServiceSession(native: session, proxy: proxy).data(for: req)
    try AccountExitRequest.check(bytes, status: (response as? HTTPURLResponse)?.statusCode ?? 0)
  }
}

// Split from LiLite Sources/PiliNative/Account/QRLogin.swift lines 5-75: QRPassport polling actor (made internal for the app module); QR code views stay in the app layer.
import Foundation

actor QRPassport {
  private let session: BiliServiceSession = {
    let c = URLSessionConfiguration.ephemeral
    let proxy = APIProxy.current()
    proxy.apply(to: c)
    c.urlCredentialStorage = nil
    c.httpCookieStorage = nil
    c.httpShouldSetCookies = false
    return BiliServiceSession(
      native: URLSession(configuration: c, delegate: APIRedirectPolicy(), delegateQueue: nil),
      proxy: proxy)
  }()
  deinit { session.native.finishTasksAndInvalidate() }
  struct Ticket: Decodable {
    let url: String
    let qrcode_key: String
  }
  struct Poll: Decodable {
    let code: Int
    let url: String?
  }
  private struct Reply<T: Decodable>: Decodable {
    let code: Int
    let message: String?
    let data: T?
  }
  private func request<T: Decodable>(_ method: String, key: String? = nil, as: T.Type) async throws
    -> (T, [HTTPCookie])
  {
    var c = URLComponents()
    c.scheme = "https"
    c.host = "passport.bilibili.com"
    c.path = "/x/passport-login/web/qrcode/" + method
    if let key { c.queryItems = [URLQueryItem(name: "qrcode_key", value: key)] }
    var r = URLRequest(url: c.url!, timeoutInterval: 15)
    r.setValue("https://www.bilibili.com/", forHTTPHeaderField: "Referer")
    let (d, response, cookies) = try await session.response(for: r)
    guard response.statusCode == 200 else {
      throw ServiceError("登录服务暂时不可用")
    }
    let reply = try JSONDecoder().decode(Reply<T>.self, from: d)
    guard reply.code == 0, let data = reply.data else {
      throw ServiceError(reply.message ?? "登录失败")
    }
    return (data, cookies)
  }
  func generate() async throws -> Ticket { try await request("generate", as: Ticket.self).0 }
  func poll(_ ticket: Ticket) async throws -> (Int, [String: String]) {
    let (p, responseCookies) = try await request("poll", key: ticket.qrcode_key, as: Poll.self)
    guard p.code == 0 else { return (p.code, [:]) }
    let allowed = Set(["SESSDATA", "bili_jct", "DedeUserID", "DedeUserID__ckMd5", "sid"])
    var cookies: [String: String] = [:]
    for cookie in responseCookies where allowed.contains(cookie.name) {
      cookies[cookie.name] = cookie.value
    }
    if let raw = p.url, let comps = URLComponents(string: raw),
      comps.scheme == "https", let host = comps.host,
      host == "bilibili.com" || host.hasSuffix(".bilibili.com")
    {
      for q in comps.queryItems ?? [] where allowed.contains(q.name) && cookies[q.name] == nil {
        cookies[q.name] = q.value
      }
    }
    return (
      0,
      cookies.filter {
        !$0.value.contains(";") && !$0.value.contains("\r") && !$0.value.contains("\n")
      }
    )
  }
}

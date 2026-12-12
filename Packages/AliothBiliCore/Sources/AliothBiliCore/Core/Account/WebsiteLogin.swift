// Split from LiLite Sources/PiliNative/Account/WebsiteLogin.swift lines 4-53: WebLoginIdentity.verify/inspect only; the WKWebView login flow and view stay in the app layer.
import Foundation

extension WebLoginIdentity {
  static func verify(_ input: [String: String]) async throws -> (
    cookies: [String: String], name: String
  ) {
    let result = try await inspect(input)
    return (result.cookies, result.name)
  }
  static func inspect(_ input: [String: String]) async throws -> WebLoginInspection {
    var values = input.filter { keys.contains($0.key) }
    guard values.values.allSatisfy(valid), values["SESSDATA"] != nil, values["bili_jct"] != nil
    else {
      throw ServiceError("尚未取得完整的登录信息，请先完成网页登录")
    }
    let config = URLSessionConfiguration.ephemeral
    config.httpCookieStorage = nil
    config.httpShouldSetCookies = false
    config.urlCredentialStorage = nil
    config.urlCache = nil
    let proxy = APIProxy.current()
    proxy.apply(to: config)
    let session = URLSession(
      configuration: config, delegate: APIRedirectPolicy(), delegateQueue: nil)
    defer { session.finishTasksAndInvalidate() }
    var req = URLRequest(
      url: URL(string: "https://api.bilibili.com/x/web-interface/nav")!, timeoutInterval: 15)
    req.setValue(
      values.keys.sorted().map { $0 + "=" + values[$0]! }.joined(separator: "; "),
      forHTTPHeaderField: "Cookie")
    req.setValue("https://www.bilibili.com/", forHTTPHeaderField: "Referer")
    let (data, http, responseCookies) = try await BiliServiceSession(native: session, proxy: proxy).response(for: req)
    struct Response: Decodable {
      let code: Int
      struct User: Decodable { let isLogin: Bool?, mid: Int64?, uname: String? }
      let data: User?
    }
    let r = try JSONDecoder().decode(Response.self, from: data)
    if (http as? HTTPURLResponse)?.statusCode == 200,
      r.code == -101 || (r.code == 0 && r.data?.isLogin == false) {
      throw ServiceError("账号未登录，请重新登录", code: -101)
    }
    guard (http as? HTTPURLResponse)?.statusCode == 200, r.code == 0, r.data?.isLogin == true,
      let mid = r.data?.mid, mid > 0
    else { throw ServiceError("登录已失效，请重新登录") }
    if let uid = values["DedeUserID"], uid != String(mid) { throw ServiceError("账号信息不匹配") }
    values["DedeUserID"] = String(mid)
    try Task.checkCancellation()
    let updated = try WebCookieJar.update(legacy: values, stored: [], cookies: responseCookies, from: req.url!, owner: String(mid))
    return .init(cookies: WebCookieJar.root(updated.legacy, updated.stored), name: r.data?.uname ?? "", responseCookies: responseCookies)
  }
}

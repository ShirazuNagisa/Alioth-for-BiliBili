// Split from LiLite Sources/PiliNative/Live/LiveShield.swift lines 3-56: LiveShield model and BiliAPI shield service; shield view stays in the app layer.
import Foundation

struct LiveShield: Decodable {
  struct User: Decodable, Identifiable {
    let uid: Int64, uname: String?
    var id: Int64 { uid }
  }
  let keyword_list: [String]?, shield_user_list: [User]?
  func adding(_ uid: Int64, name: String) -> Self {
    var users = shield_user_list ?? []
    if !users.contains(where: { $0.uid == uid }) { users.append(.init(uid: uid, uname: name)) }
    return .init(keyword_list: keyword_list, shield_user_list: users)
  }
  func hides(_ line: LiveLine) -> Bool {
    if let uid = line.uid, shield_user_list?.contains(where: { $0.uid == uid }) == true {
      return true
    }
    return keyword_list?.contains(where: { !$0.isEmpty && line.text.contains($0) }) == true
  }
}
extension BiliAPI {
  func shield(room: Int64, user: String) async throws -> LiveShield {
    struct Response: Decodable { let shield_info: LiveShield? }
    let path = "/xlive/web-room/v1/index/getInfoByUser"
    let q = try await sign([
      "room_id": String(room), "from": "0", "not_mock_enter_effect": "1", "web_location": "444.8",
    ])
    let bytes: Data
    if try await AccountJar.shared.current(.role(.heartbeat))?.id == user {
      bytes = try await fetch(path, q, host: "api.live.bilibili.com", expectedAccount: user)
    } else {
      // Personal shield edits always use the primary account, including when playback uses a guest.
      guard let main = try await AccountJar.shared.current(), main.id == user else {
        throw ServiceError("账号已切换")
      }
      var c = URLComponents()
      c.scheme = "https"
      c.host = "api.live.bilibili.com"
      c.path = path
      c.queryItems = q.map(URLQueryItem.init)
      guard let u = c.url else { throw URLError(.badURL) }
      var req = URLRequest(url: u, timeoutInterval: 18)
      req.setValue(main.header, forHTTPHeaderField: "Cookie")
      req.setValue("https://live.bilibili.com/" + String(room), forHTTPHeaderField: "Referer")
      let (data, response) = try await webResponse(req, identity: main)
      guard (response as? HTTPURLResponse)?.statusCode == 200 else {
        throw ServiceError("无法读取直播屏蔽设置")
      }
      bytes = data
    }
    struct Reply: Decodable { let code: Int, message: String?, data: Response? }
    let r = try JSONDecoder().decode(Reply.self, from: bytes)
    guard r.code == 0, let data = r.data else { throw ServiceError(r.message ?? "无法读取直播屏蔽设置") }
    return data.shield_info ?? LiveShield(keyword_list: [], shield_user_list: [])
  }
}

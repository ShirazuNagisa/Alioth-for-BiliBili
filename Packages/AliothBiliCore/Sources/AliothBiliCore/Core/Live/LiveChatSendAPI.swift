import Foundation

// Kernel addition (missing-capabilities §1.5), modeled on upstream
// Live/LiveComposer.swift:5-60. Sending is multipart and must build its own
// URLRequest with the account Cookie header (BiliAPI.submit has no multipart).

extension BiliAPI {
  /// Emoticon groups for a room.
  func liveEmoteGroups(_ room: Int64, owner: String) async throws -> [LiveEmoteChoices.Group] {
    try await read(
      "/xlive/web-ucenter/v2/emoticon/GetEmoticons",
      ["platform": "pc", "room_id": String(room)],
      host: "api.live.bilibili.com", expectedAccount: owner, as: LiveEmoteChoices.self).groups
  }

  /// Send a live chat message. Returns a non-success server message when present.
  func sendLive(_ text: String, room: Int64, emoji: Bool = false, reply: LiveReplyTarget? = nil, owner: String) async throws -> String? {
    guard let user = try await AccountJar.shared.current(), let csrf = user.csrf else {
      throw ServiceError("请先登录")
    }
    guard room > 0, user.id == owner else { throw ServiceError("账号已切换") }
    var c = URLComponents(string: "https://api.live.bilibili.com/msg/send")!
    c.queryItems = try await sign(["web_location": "444.8"]).map(URLQueryItem.init)
    let boundary = UUID().uuidString
    var req = URLRequest(url: c.url!)
    req.httpMethod = "POST"
    req.setValue("multipart/form-data; boundary=" + boundary, forHTTPHeaderField: "Content-Type")
    req.setValue("https://live.bilibili.com/\(room)", forHTTPHeaderField: "Referer")
    req.setValue(user.header, forHTTPHeaderField: "Cookie")
    var values = [
      "bubble": "0", "msg": text, "color": "16777215", "mode": "1", "fontsize": "25",
      "rnd": "\(Int(Date().timeIntervalSince1970))", "roomid": "\(room)", "csrf": csrf,
      "csrf_token": csrf,
    ]
    if emoji {
      values["dm_type"] = "1"
      values["emoticonOptions"] = "[object Object]"
    } else {
      values.merge([
        "room_type": "0", "jumpfrom": "0", "reply_mid": "0", "reply_attr": "0", "replay_dmid": "",
        "reply_type": "0", "reply_uname": "", "statistics": "{\"appId\":100,\"platform\":5}",
      ]) { $1 }
      if let reply {
        guard let fields = reply.fields(room: room, account: owner) else {
          throw ServiceError("回复对象已变更")
        }
        values.merge(fields) { $1 }
      }
    }
    var form = Data()
    for (k, v) in values {
      form.append(Data("--\(boundary)\r\nContent-Disposition: form-data; name=\"\(k)\"\r\n\r\n\(v)\r\n".utf8))
    }
    form.append(Data("--\(boundary)--\r\n".utf8))
    req.httpBody = form
    guard try await AccountJar.shared.current()?.id == owner else { throw ServiceError("账号已切换") }
    let (bytes, response) = try await webResponse(req, identity: user)
    struct Result: Decodable { let code: Int, message: String?, msg: String? }
    let result = try JSONDecoder().decode(Result.self, from: bytes)
    let issue = [result.message, result.msg].compactMap { $0 }.first { !$0.isEmpty }
    guard (response as? HTTPURLResponse)?.statusCode == 200, result.code == 0 else {
      throw ServiceError(issue ?? "弹幕发送失败")
    }
    return issue.flatMap { ["0", "ok", "success", "发送成功"].contains($0.lowercased()) ? nil : $0 }
  }
}

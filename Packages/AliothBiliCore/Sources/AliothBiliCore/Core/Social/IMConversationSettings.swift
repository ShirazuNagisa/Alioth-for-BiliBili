// Split from LiLite Sources/PiliNative/Social/IMConversationSettings.swift lines 5-84: BiliAPI IMOther/IMPushState services and piliIMChanged notification; settings view stays in the app layer.
import Foundation
import AliothWire

extension BiliAPI {
  struct IMOther: Decodable { let mid: Int64, name: String?, face: String?, sign: String? }
  struct IMPushState: Decodable {
    let follow_status: Int?, push_setting: Int?, show_push_setting: Int?
  }
  func imPeople(_ ids: [Int64], owner: String) async throws -> [IMOther] {
    let ids = Array(Set(ids.filter { $0 > 0 })).sorted()
    guard !ids.isEmpty else { return [] }
    var people = [Int64: IMOther]()
    var failure: Error?
    // These are cookie-authenticated GETs, not settings mutations: no CSRF prerequisite.
    for start in stride(from: 0, to: ids.count, by: 50) {
      try Task.checkCancellation()
      let batch = Array(ids[start..<min(start + 50, ids.count)])
      let path = "/x/im/user_infos"
      do {
        let values = try await read(
          path, ["uids": batch.map(String.init).joined(separator: ","), "build": "0", "mobi_app": "web"],
          host: "api.vc.bilibili.com", expectedAccount: owner, as: [IMOther].self)
        for value in values where batch.contains(value.mid) { people[value.mid] = value }
      } catch {
        try Task.checkCancellation()
        failure = error
        await DiagnosticJournal.shared.add("消息", "\(path) · \(String(describing: error))")
      }
      let missing = batch.filter { people[$0] == nil }
      if !missing.isEmpty {
        // The current web message client uses UID-keyed cards, unlike user_infos' array.
        let path = "/x/polymer/pc-electron/v1/user/cards"
        do {
          let cards = try await read(
            path, ["uids": missing.map(String.init).joined(separator: ","), "build": "0", "mobi_app": "web"],
            expectedAccount: owner, as: [String: IMOther].self)
          for id in missing {
            if let card = cards[String(id)], card.mid == id { people[id] = card }
          }
        } catch {
          try Task.checkCancellation()
          failure = error
          await DiagnosticJournal.shared.add("消息", "\(path) · \(String(describing: error))")
        }
      }
    }
    try Task.checkCancellation()
    guard try await AccountJar.shared.current()?.id == owner else { throw ServiceError("账号已切换") }
    let missing = ids.count - people.count
    if missing > 0 {
      await DiagnosticJournal.shared.add("消息", "会话资料缺少 \(missing)/\(ids.count) 项")
    }
    if people.isEmpty { throw failure ?? ServiceError("没有返回会话用户资料") }
    return ids.compactMap { people[$0] }
  }
  func imSettingsRead<T: Decodable>(
    _ path: String, _ query: [String: String], owner: String, as: T.Type
  ) async throws -> T {
    guard
      [
        "/x/im/user_infos", "/link_setting/v1/link_setting/get_session_ss",
        "/link_setting/v1/link_setting/get_msg_dnd",
      ].contains(path), let a = try await AccountJar.shared.current(), a.id == owner,
      let csrf = a.csrf
    else { throw ServiceError("请重新登录") }
    var f = query
    f["csrf"] = csrf
    f["csrf_token"] = csrf
    f["build"] = "0"
    f["mobi_app"] = "web"
    return try await read(path, f, host: "api.vc.bilibili.com", expectedAccount: owner, as: T.self)
  }
  func imPeerPush(_ target: Int64, enabled: Bool, owner: String) async throws {
    guard target > 0, let a = try await AccountJar.shared.current(), a.id == owner else {
      throw ServiceError("账号已切换")
    }
    _ = try await messageForm(
      "/link_setting/v1/link_setting/set_push_ss",
      fields: ["talker_uid": String(target), "setting": enabled ? "0" : "1"], query: [:], account: a
    )
  }
}
extension Notification.Name { static let piliIMChanged = Self("PiliNative.IMChanged") }

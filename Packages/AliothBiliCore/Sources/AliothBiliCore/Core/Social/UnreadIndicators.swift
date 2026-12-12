// Split from LiLite Sources/PiliNative/Social/UnreadIndicators.swift lines 4-89: BiliAPI unread service and UnreadIndicators tracker; BadgePreferences view stays in the app layer.
import Combine
import Foundation
import AliothWire

extension BiliAPI {
  func unreadMessages(_ uid: String, mask: Int) async throws -> Int64 {
    let direct: [String: Int64]
    let feed: [String: Int64]
    if mask & 1 != 0 {
      direct = try await read(
        "/session_svr/v1/session_svr/single_unread",
        ["build": "0", "mobi_app": "web", "unread_type": "0", "web_location": "333.1365"],
        host: "api.vc.bilibili.com", expectedAccount: uid, as: IMUnreadFields.self
      ).values
    } else {
      direct = [:]
    }
    if mask & 30 != 0 {
      feed = try await read(
        "/x/msgfeed/unread", ["build": "0", "mobi_app": "web"], expectedAccount: uid,
        as: IMUnreadFields.self
      ).values
    } else {
      feed = [:]
    }
    return UnreadTotals.messages(mask, direct, feed)
  }
  func unreadDynamics(_ uid: String) async throws -> Int64? {
    guard let owner = try await AccountJar.shared.current(), owner.id == uid else {
      throw ServiceError("账号已切换")
    }
    if owner.mobileToken?.isEmpty == false {
      return try await socialService(for: uid).unseenCount()
    }
    guard let baseline = UserDefaults.standard.string(forKey: "social.feed.baseline." + uid),
      !baseline.isEmpty
    else { return nil }
    struct Update: Decodable { let update_num: Int64 }
    return try await read(
      "/x/polymer/web-dynamic/v1/feed/all/update", ["type": "all", "update_baseline": baseline],
      expectedAccount: uid, as: Update.self
    ).update_num
  }
}
@MainActor final class UnreadIndicators: ObservableObject {
  @Published private(set) var messages: Int64 = 0
  @Published private(set) var dynamics: Int64 = 0
  private var owner: String?, generation = UUID()
  func count(for uid: String?, messages wantMessages: Bool) -> Int64 {
    guard let uid, uid == owner else { return 0 }
    return wantMessages ? messages : dynamics
  }
  func clearDynamics() { if dynamics != 0 { dynamics = 0 } }
  func track(
    uid: String?, active: Bool, showMessages: Bool, showDynamics: Bool, mask: Int, periodic: Bool,
    minutes: Int
  ) async {
    let stamp = UUID()
    generation = stamp
    if owner != uid {
      owner = uid
      if messages != 0 { messages = 0 }
      if dynamics != 0 { dynamics = 0 }
    }
    if !showMessages && messages != 0 { messages = 0 }
    if !showDynamics && dynamics != 0 { dynamics = 0 }
    guard let uid, active, showMessages || showDynamics else { return }
    var first = true
    repeat {
      let readMessages = first && showMessages
      await withTaskGroup(of: (Bool, Int64?).self) { group in
        if readMessages {
          group.addTask { (true, try? await BiliAPI.shared.unreadMessages(uid, mask: mask)) }
        }
        if showDynamics { group.addTask { (false, try? await BiliAPI.shared.unreadDynamics(uid)) } }
        for await (isMessage, number) in group {
          guard !Task.isCancelled, generation == stamp, let number else { continue }
          let value = max(0, number)
          if isMessage { if messages != value { messages = value } }
          else if dynamics != value { dynamics = value }
        }
      }
      first = false
      guard showDynamics && periodic && active && !Task.isCancelled && generation == stamp else {
        return
      }
      do { try await Task.sleep(for: .seconds(min(1440, max(1, minutes)) * 60)) } catch { return }
    } while !Task.isCancelled && generation == stamp
  }
}

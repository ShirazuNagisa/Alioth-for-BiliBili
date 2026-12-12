// Split from LiLite Sources/PiliNative/Social/Inbox.swift lines 5-153: Conversation/DirectMessage models and BiliAPI IM services; Inbox and row views stay in the app layer.
import Foundation
struct Conversation: Decodable, Identifiable {
  struct AccountInfo: Decodable { let name: String?, pic_url: String? }
  let talker_id: Int64, session_type: Int, unread_count: Int?
  let last_msg: DirectMessage?
  var top_ts: Int64? = nil
  var is_dnd: Int? = nil
  var serviceRecipient: Int64? = nil
  var session_ts: Int64? = nil
  var system_msg_type: Int? = nil
  var account_info: AccountInfo? = nil
  var group_name: String? = nil, group_cover: String? = nil
  // System talker IDs are not member UIDs; their identity belongs to the session.
  var profile: BiliAPI.IMOther? {
    let name = session_type == 2 ? group_name : account_info?.name
    let face = session_type == 2 ? group_cover : account_info?.pic_url
    guard name?.isEmpty == false || face?.isEmpty == false else { return nil }
    return .init(mid: talker_id, name: name?.isEmpty == false ? name : nil,
                 face: face?.isEmpty == false ? face : nil, sign: nil)
  }
  var needsUserProfile: Bool {
    session_type == 1 && (system_msg_type ?? 0) == 0 && profile == nil
  }
  var receiver: Int64? {
    let target = serviceRecipient ?? talker_id
    return session_type == 1 && target > 0 ? target : nil
  }
  var id: String { "\(session_type):\(talker_id)" }
}
struct DirectMessage: Decodable, Identifiable {
  let contentCache = IMMessageContentCache()
  private enum CodingKeys: String, CodingKey {
    case msg_key, msg_seqno, sender_uid, content, msg_type, timestamp, msg_status, msg_source
  }
  let msg_key: MessageKey?
  let msg_seqno: Int64?
  let sender_uid: Int64?
  let content: String?
  let msg_type: Int?
  let timestamp: Int64?
  var msg_status: Int? = nil, msg_source: Int? = nil
  var id: String {
    if let n = msg_seqno, n > 0 { return "s:" + String(n) }
    if let k = IMHistoryPolicy.key(msg_key?.value) { return "k:" + k }
    return "f:" + String(sender_uid ?? 0) + ":" + String(timestamp ?? 0) + ":"
      + String(content?.hashValue ?? 0)
  }
  var payload: [String: Any] {
    contentCache.payload(content)
  }
  var card: IMCardBody { contentCache.card(for: self) }
  var text: String {
    if msg_type == 5 || msg_status == 1 { return "已撤回一条消息" }
    let p = payload
    return (p["content"] as? String) ?? (p["title"] as? String) ?? (p["text"] as? String)
      ?? (msg_type == 2 ? "图片" : "消息")
  }
  var image: URL? {
    guard msg_type == 2 || msg_type == 6, let s = payload["url"] as? String else { return nil }
    return httpsURL(s)
  }
}
extension BiliAPI {
  func conversations(cursor: String?, owner: String) async throws -> Page<Conversation> {
    struct R: Decodable {
      let session_list: [Conversation]?
      let has_more: Int?
    }
    var q = [
      "session_type": "1", "group_fold": "1", "unfollow_fold": "0", "sort_rule": "2", "build": "0",
      "mobi_app": "web",
    ]
    q["end_ts"] = cursor
    let r = try await read(
      "/session_svr/v1/session_svr/get_sessions", try await sign(q), host: "api.vc.bilibili.com",
      expectedAccount: owner, as: R.self)
    return Page(
      items: r.session_list ?? [],
      next: r.has_more == 1 ? r.session_list?.last?.session_ts.map(String.init) : nil)
  }
  struct MessageHistoryPage {
    let items: [DirectMessage], next: String?, emotes: [String: RichNode.Emote],
      revoked: Set<String>, acknowledge: Int64?
    init(
      messages: [DirectMessage], before: Int64?, hasMore: Bool, minSeq: Int64?,
      emotes: [String: RichNode.Emote]
    ) {
      self.emotes = emotes
      let seqs = messages.compactMap(\.msg_seqno)
      next = IMHistoryPolicy.older(flag: hasMore, minimum: minSeq, sequences: seqs, before: before)
      revoked = Set(
        messages.compactMap { m in
          m.msg_type == 5
            ? IMHistoryPolicy.recall(m.content)
            : (m.msg_status == 1 ? IMHistoryPolicy.key(m.msg_key?.value) : nil)
        })
      items = messages.filter { $0.msg_type != 5 }
      acknowledge =
        before != nil
          || (messages.count == 1 && messages[0].msg_type == 18 && messages[0].msg_source == 18)
        ? nil : seqs.filter { $0 > 0 }.max()
    }
  }
  func messages(_ c: Conversation, cursor: String?, uid: String) async throws -> MessageHistoryPage
  {
    guard let identity = try await AccountJar.shared.current(credentials:.mobile), identity.id == uid else {
      throw ServiceError("账号已切换")
    }
    let before = cursor.flatMap(Int64.init)
    if cursor != nil && (before ?? 0) <= 0 { throw ServiceError("消息页码无效") }
    var dictionary = [String: RichNode.Emote]()
    func add(_ text: String?, _ raw: String?, _ gif: String?, _ size: Int?) {
      guard let text, !text.isEmpty, dictionary[text] == nil,
        let u = raw.flatMap(GalleryPicture.source) ?? gif.flatMap(GalleryPicture.source)
      else { return }
      dictionary[text] = .init(
        name: text, url: u, size: size ?? 1, jump: nil, jumpTitle: nil,
        animation: gif.flatMap(GalleryPicture.source))
    }
    if c.session_type == 1, identity.mobileToken?.isEmpty == false {
      let r = try await instantMessaging(for: uid).history(talker: c.talker_id, before: before)
      for e in r.eInfos { add(e.text, e.url, e.gifURL, Int(e.size)) }
      let list = r.messages.map { m in
        DirectMessage(
          msg_key: m.msgKey == 0 ? nil : MessageKey(String(m.msgKey)), msg_seqno: m.msgSeqno,
          sender_uid: m.senderUid, content: m.content, msg_type: Int(m.msgType),
          timestamp: m.timestamp, msg_status: Int(m.msgStatus), msg_source: Int(m.msgSource))
      }
      return .init(
        messages: list, before: before, hasMore: r.hasMore_p == 1, minSeq: r.minSeqno,
        emotes: dictionary)
    }
    struct R: Decodable {
      struct Face: Decodable { let text: String?, url: String?, gif_url: String?, size: Int? }
      let messages: [DirectMessage]?, has_more: Int?, min_seqno: Int64?, e_infos: [Face]?
    }
    var q = [
      "talker_id": String(c.talker_id), "session_type": String(c.session_type), "size": "20",
      "sender_device_id": "1", "build": "0", "mobi_app": "web",
    ]
    q["end_seqno"] = cursor
    let r = try await read(
      "/svr_sync/v1/svr_sync/fetch_session_msgs", try await sign(q), host: "api.vc.bilibili.com",
      expectedAccount: uid, as: R.self)
    for e in r.e_infos ?? [] { add(e.text, e.url, e.gif_url, e.size) }
    return .init(
      messages: r.messages ?? [], before: before, hasMore: r.has_more == 1, minSeq: r.min_seqno,
      emotes: dictionary)
  }
}

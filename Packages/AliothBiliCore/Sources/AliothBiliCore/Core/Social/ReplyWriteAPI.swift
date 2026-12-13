import Foundation

// Kernel addition (missing-capabilities §1.3), modeled on upstream
// Social/Compose.swift:417 (send) and Social/Discussion.swift:1284 (actions).
// Field building reuses ReplyComposeAddress.fields; local archiving uses
// ReplyArchive.capture with the raw submitResponse payload.

/// Receipt of a posted reply.
struct ReplyReceipt {
  let rpid: Int64?
}

enum ReplyActionKind: String {
  case like = "action", hate, top, del, report
}

extension BiliAPI {
  /// Post a comment/reply. Returns the new rpid (when the server echoes it)
  /// after archiving the local copy via ReplyArchive.
  func sendReply(
    _ address: ReplyComposeAddress, text: String, mentionIDs: [String: Int64] = [:],
    share: Bool = false, targetName: String? = nil, owner: String
  ) async throws -> ReplyReceipt {
    let fields = try address.fields(text: text, mentionIDs: mentionIDs, share: share, targetName: targetName)
    let data = try await submitResponse("/x/v2/reply/add", fields, expectedAccount: owner)
    try? await ReplyArchive.shared.capture(data, oid: address.oid, type: address.type, root: address.root, uid: owner)
    return ReplyReceipt(rpid: address.receiptID(data))
  }

  /// Like/hate/top/delete/report a reply. `on` only applies to like/hate/top.
  func replyAction(oid: Int64, type: Int, rpid: Int64, kind: ReplyActionKind, on: Bool = true, owner: String) async throws {
    var fields = ["oid": String(oid), "type": String(type), "rpid": String(rpid)]
    if kind != .del { fields["action"] = on ? "1" : "0" }
    try await submit("/x/v2/reply/" + kind.rawValue, fields, expectedAccount: owner)
    if kind == .del {
      try? await ReplyArchive.shared.remove(rpid, uid: owner)
    }
  }
}

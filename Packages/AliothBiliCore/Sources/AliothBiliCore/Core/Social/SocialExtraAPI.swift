import Foundation

// Kernel additions for social inventory gaps §10 (#5 dialogue, #8 mentions),
// modeled on upstream Social/ComposePickers.swift:71 and the ReplyGateway
// Thread.dialogue path (Wire).

extension BiliAPI {
  /// Dialogue (楼中楼) thread rows for one second-level reply, as kernel Reply models.
  func dialogue(oid: Int64, type: Int, root: Int64, id: Int64, owner: String?) async throws -> [Reply] {
    let page = try await commentService(for: owner).list(
      oid: oid, type: Int64(type), thread: .dialogue(root: root, id: id), newest: false)
    return page.rows.map { Reply($0) }
  }

  /// @mention candidates for composers (grouped users).
  func mentionGroups(keyword: String, owner: String?) async throws -> [MomentMentionGroup] {
    struct Response: Decodable { let groups: [MomentMentionGroup]? }
    var fields = ["web_location": "333.1365"]
    let term = keyword.trimmingCharacters(in: .whitespacesAndNewlines)
    if !term.isEmpty { fields["keyword"] = term }
    let r = try await read(
      "/x/polymer/web-dynamic/v1/mention/search", fields,
      expectedAccount: owner, as: Response.self)
    return r.groups ?? []
  }
}

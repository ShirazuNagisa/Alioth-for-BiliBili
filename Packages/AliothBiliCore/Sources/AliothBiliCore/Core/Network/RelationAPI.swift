import Foundation

// Kernel addition (missing-capabilities §1.1), modeled on upstream
// Social/CreatorQuickRelation.swift:129-190, Social/CreatorVideoPanel.swift:134,
// Social/CreatorPanelIdentity.swift:80. Routing: these paths are not in
// AccountServices table, so they follow the .main role — matching upstream,
// which passes the main account as expectedAccount.

/// Follow state of one creator (`attribute == 128` means blacklisted).
struct CreatorRelation: Decodable {
  let attribute: Int?, tag: [Int]?, special: Int?, mtime: Int64?
  var followed: Bool { attribute == 2 || attribute == 6 || attribute == 1 }
}

struct RelationStats: Decodable {
  let follower: Int64?, following: Int64?
}

/// Card response (avatar/name/level/VIP/follow state) for space headers.
struct CreatorCard: Decodable {
  struct VIP: Decodable { let status: Int, type: Int }
  let mid: Int64, name: String?, face: String?, level: Int?, isSeniorMember: Int?, isFollowed: Bool?, vip: VIP?
  private enum CodingKeys: String, CodingKey { case card, following }
  private enum CardKeys: String, CodingKey { case mid, is_senior_member }
  init(from decoder: Decoder) throws {
    let data = try decoder.container(keyedBy: CodingKeys.self)
    let card = try data.nestedContainer(keyedBy: CardKeys.self, forKey: .card)
    let person = try data.decode(CreatorSpaceRecord.Person.self, forKey: .card)
    guard let id = try card.decode(ServiceID.self, forKey: .mid).number, id > 0 else {
      throw DecodingError.dataCorruptedError(forKey: .mid, in: card, debugDescription: "Invalid creator ID")
    }
    mid = id
    name = person.name
    face = person.face
    level = person.level.flatMap(Int.init(exactly:))
    isSeniorMember = (try? card.decode(ServiceID.self, forKey: .is_senior_member))?.number.flatMap(Int.init(exactly:))
    isFollowed = try? data.decodeIfPresent(Bool.self, forKey: .following)
    vip = VIP(status: person.vipStatus, type: person.vipType)
  }
}

extension BiliAPI {
  /// Current follow state. `owner` is the acting (main) account UID.
  func relation(fid: Int64, owner: String) async throws -> CreatorRelation {
    try await read("/x/relation", ["fid": String(fid)], expectedAccount: owner, as: CreatorRelation.self)
  }

  /// Follow (following=true) or unfollow. Blacklist removal is `removeFromBlacklist`.
  func setFollow(_ fid: Int64, following: Bool, owner: String) async throws {
    try await submit(
      "/x/relation/modify",
      ["fid": String(fid), "act": following ? "1" : "2", "re_src": "11"],
      expectedAccount: owner)
  }

  /// Remove a creator from the blacklist (act=6); also unblocks recommendation rules upstream.
  func removeFromBlacklist(_ fid: Int64, owner: String) async throws {
    try await submit(
      "/x/relation/modify",
      ["fid": String(fid), "act": "6", "re_src": "11"],
      expectedAccount: owner)
  }

  /// Special-follow (特别关注) toggle.
  func setSpecialFollow(_ fid: Int64, special: Bool, owner: String) async throws {
    try await submit(
      "/x/relation/tag/special/" + (special ? "add" : "del"),
      ["fid": String(fid)], expectedAccount: owner)
  }

  func relationStats(vmid: Int64, owner: String) async throws -> RelationStats {
    try await read("/x/relation/stat", ["vmid": String(vmid)], expectedAccount: owner, as: RelationStats.self)
  }

  func creatorCard(mid: Int64, owner: String) async throws -> CreatorCard {
    try await read(
      "/x/web-interface/card", ["mid": String(mid), "photo": "false"],
      expectedAccount: owner, as: CreatorCard.self)
  }
}

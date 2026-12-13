import Foundation

// Kernel addition (missing-capabilities §2.2/§2.3), modeled on upstream
// Discover/SeasonLibrary.swift:80,254,361,397,417 and SeasonIntro.swift:979.

struct SeasonFollowStatus: Decodable {
  let follow: Int?, followStatus: Int?
  enum CodingKeys: String, CodingKey { case follow, followStatus = "follow_status" }
}

extension BiliAPI {
  /// Follow state of one season (`follow` non-zero means following).
  func seasonFollowStatus(seasonID: Int64, owner: String) async throws -> SeasonFollowStatus {
    try await read(
      "/pgc/view/web/season/user/status", ["season_id": String(seasonID)],
      expectedAccount: owner, as: SeasonFollowStatus.self)
  }

  /// Follow (<0), unfollow (0), or move to a watch-status bucket (>0).
  func setSeasonFollow(seasonID: Int64, status: Int, owner: String) async throws {
    var fields = ["season_id": String(seasonID)]
    if status > 0 { fields["status"] = String(status) }
    try await submit(
      "/pgc/web/follow/" + (status < 0 ? "add" : status == 0 ? "del" : "status/update"),
      fields, expectedAccount: owner)
  }

  /// Batch move seasons to a status bucket (0 removes).
  func moveSeasons(ids: [Int64], to status: Int, owner: String) async throws {
    var fields = ["season_id": ids.sorted().map(String.init).joined(separator: ",")]
    if status > 0 { fields["status"] = String(status) }
    try await submit(
      status == 0 ? "/pgc/web/follow/del" : "/pgc/web/follow/status/update",
      fields, expectedAccount: owner)
  }

  /// My followed seasons/shows list (`type`: 1 追番 / 2 追剧 等).
  func followedSeasons(uid: String, type: Int, page: Int, status: Int = 0, owner: String) async throws -> Page<Season> {
    struct ListResult: Decodable { let list: [Season]?, total: Int? }
    var q = ["vmid": uid, "type": String(type), "pn": String(page), "ps": "15"]
    if status > 0 { q["follow_status"] = String(status) }
    let r = try await read(
      "/x/space/bangumi/follow/list", q, expectedAccount: owner, as: ListResult.self)
    return .init(
      items: r.list ?? [],
      next: page * 15 < (r.total ?? 0) ? String(page + 1) : nil,
      reportedTotal: r.total)
  }
}

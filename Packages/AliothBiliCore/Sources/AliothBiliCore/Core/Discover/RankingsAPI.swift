import Foundation

// Kernel additions (missing-capabilities §1.6 related, §1.8 rankings/weekly,
// §1.7 partition decision, §2.1 video tags, §2.15 search default word),
// modeled on upstream Discover/Rankings.swift:124,186,
// Playback/ArchiveIntro.swift:106 and Discover/SeasonCatalogView.swift:119.
//
// §1.7 decision: LiLite has no content-partition tree endpoint. The kernel
// partitions source is therefore `/x/web-interface/ranking/v2` filtered by
// `rid` (partition id), with tab definitions taken from the staged
// HomeChannel/NavigationRules. No invented endpoints.

/// One weekly-must-watch issue.
struct RankWeek: Decodable, Identifiable {
  let number: Int, subject: String?, name: String?
  var id: Int { number }
}

/// Video tag (detail/tag payload).
struct VideoTag: Decodable, Identifiable {
  let tag_id: Int64, tag_name: String
  var id: Int64 { tag_id }
}

extension BiliAPI {
  /// Related videos for the detail page's "相关推荐" rail.
  func related(bvid: String, owner: String) async throws -> [Video] {
    try await read(
      "/x/web-interface/archive/related", ["bvid": bvid],
      expectedAccount: owner, as: [Video].self)
  }

  /// Ranking chart for a partition (`rid`, see HomeChannel). Unfiltered server order.
  func ranking(rid: Int64, owner: String) async throws -> [Video] {
    struct Result: Decodable { let list: [Video]? }
    let r = try await read(
      "/x/web-interface/ranking/v2",
      try await sign(["rid": String(rid), "type": "all"]),
      expectedAccount: owner, as: Result.self)
    return r.list ?? []
  }

  /// Weekly-must-watch issue list （每周必看期数）.
  func rankingWeeks(owner: String) async throws -> [RankWeek] {
    struct Weeks: Decodable { let list: [RankWeek]? }
    let r = try await read(
      "/x/web-interface/popular/series/list",
      try await sign(["web_location": "333.934"]),
      expectedAccount: owner, as: Weeks.self)
    return r.list ?? []
  }

  /// Tags of one video part.
  func videoTags(bvid: String, cid: Int64, owner: String) async throws -> [VideoTag] {
    try await read(
      "/x/web-interface/view/detail/tag", ["bvid": bvid, "cid": String(cid)],
      expectedAccount: owner, as: [VideoTag].self)
  }

  /// Search default word (shown as the search field placeholder).
  func searchDefaultWord(owner: String) async throws -> String? {
    struct Payload: Decodable {
      struct Show: Decodable { let name: String? }
      let show_name: Show?
    }
    let r = try await read(
      "/x/web-interface/wbi/search/default", [:],
      expectedAccount: owner, as: Payload.self)
    return r.show_name?.name
  }
}

import Foundation

// Kernel additions (missing-capabilities §2.16), modeled on upstream
// Discover/ArticleReader.swift:592, Discover/DiscoveryExtras.swift:27,
// Playback/VideoSummary.swift:78.

/// AI video conclusion (summary + outline).
struct VideoConclusion: Decodable {
  struct Outline: Decodable {
    struct Point: Decodable { let timestamp: Int?, content: String? }
    let title: String?, partOutline: [Point]?
    enum CodingKeys: String, CodingKey { case title, partOutline = "part_outline" }
  }
  let summary: String?, outline: [Outline]?
}

extension BiliAPI {
  /// Report watch time (article type "5" upstream; video heartbeat is separate).
  func reportWatch(aid: Int64, type: String = "5", owner: String) async throws {
    try await submit(
      "/x/v2/history/report", ["aid": String(aid), "type": type],
      expectedAccount: owner)
  }

  /// Current online viewers (total may arrive as string or number).
  func onlineTotal(bvid: String, cid: Int64, aid: Int64?, owner: String) async throws -> String? {
    struct Response: Decodable {
      let total: String?
      init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        if let s = try? c.decode(String.self, forKey: .total) {
          total = s
        } else {
          total = (try? c.decode(Int.self, forKey: .total)).map(String.init)
        }
      }
      enum CodingKeys: String, CodingKey { case total }
    }
    var q = ["cid": String(cid), "bvid": bvid]
    if let aid, aid > 0 { q["aid"] = String(aid) }
    return try await read("/x/player/online/total", q, expectedAccount: owner, as: Response.self).total
  }

  /// AI summary + outline for a part. `code == 1` means unavailable (returns nil).
  func conclusion(bvid: String, cid: Int64, upMid: Int64?, owner: String) async throws -> VideoConclusion? {
    struct Response: Decodable {
      let code: Int, modelResult: VideoConclusion?
      enum CodingKeys: String, CodingKey { case code, modelResult = "model_result" }
    }
    var q = ["bvid": bvid, "cid": String(cid)]
    if let upMid, upMid > 0 { q["up_mid"] = String(upMid) }
    let r = try await read(
      "/x/web-interface/view/conclusion/get", try await sign(q),
      expectedAccount: owner, as: Response.self)
    if r.code == 1 { return nil }
    guard r.code == 0 else { throw ServiceError("视频总结暂不可用（\(r.code)）") }
    return r.modelResult
  }
}

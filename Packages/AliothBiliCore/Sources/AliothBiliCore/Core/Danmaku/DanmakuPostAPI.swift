import Foundation

// Kernel addition (missing-capabilities §1.4), modeled on upstream
// Danmaku/BulletComposer.swift:99-130. On success the caller registers the
// bullet locally and notifies BulletRecall (done here for the recall side).

extension BiliAPI {
  /// Post a video danmaku. Returns the server dmid when echoed back.
  /// - Parameters:
  ///   - gradient: VIP gradient danmaku (adds `colorful` and forces color white).
  func postDanmaku(
    bvid: String, cid: Int64, text: String, time: Double,
    mode: Int = 1, color: Int, fontSize: Int = 25, gradient: Bool = false,
    owner: String
  ) async throws -> Int64? {
    guard [1, 4, 5].contains(mode), [18, 25].contains(fontSize), (0...0xffffff).contains(color) else {
      throw ServiceError("弹幕参数无效")
    }
    var fields = [
      "type": "1", "oid": String(cid), "bvid": bvid, "msg": text,
      "progress": String(Int64(time * 1000)), "mode": String(mode),
      "color": String(gradient ? 0xffffff : color),
      "fontsize": String(fontSize), "pool": "0",
      "rnd": String(Int64(Date().timeIntervalSince1970 * 1_000_000)),
    ]
    if gradient { fields["colorful"] = String(Bullet.vipGradient) }
    let data = try await submitResponse("/x/v2/dm/post", fields, expectedAccount: owner)
    struct Response: Decodable {
      struct Entry: Decodable { let dmid: ServiceID?, dmid_str: ServiceID? }
      let data: Entry?
    }
    let dmid = (try? JSONDecoder().decode(Response.self, from: data).data).flatMap { $0?.dmid?.number ?? $0?.dmid_str?.number }
    await BulletRecall.shared.posted(dmid, cid: cid, author: owner)
    return dmid
  }
}

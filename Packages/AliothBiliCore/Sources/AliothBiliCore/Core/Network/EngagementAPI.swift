import Foundation

// Kernel addition (missing-capabilities §1.2), modeled on upstream
// Playback/EngagementBar.swift:290 (state read) and
// Library/CloudLibrarySource.swift:106 / Library/PickFolder.swift:106 (favorite write).
// Like/coin/triple/later request building already lives in PlaybackSocialRequest.

extension BiliAPI {
  /// Current like/coin/favorite state for an archive.
  func engagement(bvid: String, owner: String) async throws -> VideoEngagement {
    try await read(
      "/x/web-interface/archive/relation", ["bvid": bvid],
      expectedAccount: owner, as: VideoEngagement.self)
  }

  /// Current engagement state for a season episode.
  func engagement(episode: Int64, owner: String) async throws -> VideoEngagement {
    try await read(
      "/pgc/season/episode/community", ["ep_id": String(episode)],
      expectedAccount: owner, as: VideoEngagement.self)
  }

  /// Add to / remove from favorite folders in one batch-deal call.
  /// Empty add/remove lists are simply omitted from the request.
  func favorite(_ item: EngagementItem, add: [Int64], remove: [Int64], owner: String) async throws {
    guard let rid = item.rid, rid > 0 else { throw ServiceError("没有可收藏的对象") }
    var fields = ["resources": "\(rid):\(item.type)"]
    if !add.isEmpty { fields["add_media_ids"] = add.map(String.init).joined(separator: ",") }
    if !remove.isEmpty { fields["del_media_ids"] = remove.map(String.init).joined(separator: ",") }
    guard fields.count > 1 else { return }
    try await submit("/x/v3/fav/resource/batch-deal", fields, expectedAccount: owner)
  }
}

import Foundation

// Kernel addition (missing-capabilities §2.4), modeled on upstream
// Live/LiveViews.swift:843 (room header via getH5InfoByRoom).

extension BiliAPI {
  /// Full room header (room_info + anchor_info) for an opened room.
  func roomInfo(roomid: Int64, owner: String) async throws -> LiveRoomHeader {
    try await read(
      "/xlive/web-room/v1/index/getH5InfoByRoom", ["room_id": String(roomid)],
      host: "api.live.bilibili.com", expectedAccount: owner, as: LiveRoomHeader.self)
  }
}

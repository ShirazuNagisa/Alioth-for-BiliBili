import AliothDesignSystem
import Foundation

/// 契约 `LiveService` 的内核适配：推荐流 / 分区流 / 一级分区。
///
/// 分页游标（页码）与身份全部留在内核与适配层，视图只消费 `LiveRoomPage`。
/// 内核两条列表路径的身份不同（推荐流走 `.recommend`，分区流落 `.main`），
/// 这里原样调用 `rooms(area:child:page:)`，不自己拼请求。
@MainActor
final class LiveServiceAdapter: LiveService {
  func recommended(page: Int) async throws -> LiveRoomPage {
    try await BiliAPI.shared.liveDirectory(parent: nil, page: page)
  }

  func rooms(parent: Int, page: Int) async throws -> LiveRoomPage {
    // 一级分区编号非正时退回推荐流，避免把 0 当分区发给服务端。
    guard parent > 0 else { return try await recommended(page: page) }
    return try await BiliAPI.shared.liveDirectory(parent: parent, page: page)
  }

  /// 一级分区（chips）。内核走移动端接口，需要 `access_key`：
  /// 游客或没有移动端授权时接口会失败，这里让错误原样冒出去，
  /// 由视图层隐藏 chips——**不伪造**分区。
  func areas() async throws -> [LiveAreaModel] {
    // 身份取自账号罐（内核唯一事实来源），与内核 `guard role?.id == owner` 对齐。
    let owner = try? await AccountJar.shared.current(.role(.recommend))?.id
    return try await BiliAPI.shared.liveDirectoryAreas(owner: owner)
  }
}

/// 契约 `LiveRoomService` 的内核适配：房间头部信息（标题 / 主播 / 封面）。
///
/// 只读接口，游客也能取；失败时上层退回列表带入的房间信息。
@MainActor
final class LiveRoomServiceAdapter: LiveRoomService {
  func header(roomID: Int64, viewer: String) async throws -> LiveRoomDetailModel {
    try await BiliAPI.shared.liveRoomDetail(roomID: roomID, viewer: viewer)
  }
}

// 在 `BiliAPI` 的 actor 隔离内完成内核模型映射：
// `Page<LiveRoom>` / `LiveRoomHeader` 不是 `Sendable`，直接把内核结果带出
// actor 会触发并发警告（与 `VideoDetailServiceAdapter` 同一套做法）。
extension BiliAPI {
  fileprivate func liveDirectory(parent: Int?, page: Int) async throws -> LiveRoomPage {
    let result = try await rooms(area: parent, child: nil, page: page)
    return LiveRoomPage(
      items: result.items.map(LiveMapper.room),
      // 内核按「本页是否满 20 条」给出下一页页码，原样透传。
      nextPage: result.next.flatMap(Int.init)
    )
  }

  fileprivate func liveDirectoryAreas(owner: String?) async throws -> [LiveAreaModel] {
    let sections = try await liveAreaSections(owner: owner)
    var seen = Set<String>()
    return sections.compactMap(LiveMapper.area).filter { seen.insert($0.id).inserted }
  }

  fileprivate func liveRoomDetail(roomID: Int64, viewer: String) async throws -> LiveRoomDetailModel {
    let header = try await roomInfo(roomid: roomID, owner: viewer)
    return LiveMapper.detail(header, roomID: roomID)
  }
}

import AliothDesignSystem
import Foundation

/// 内核直播模型 → 契约展示模型。
///
/// 视图层只认 `AliothDesignSystem` 的模型，内核类型不越过适配层。缺字段一律留
/// nil / 空串，**不编造**：没有封面的房间不拿 `system_cover` 之外的地址硬凑，
/// 没有主播名的房间也不写「未知主播」。
///
/// 映射在 `BiliAPI` 的 actor 隔离内调用（见 `LiveServiceAdapter`）：
/// `Page<LiveRoom>` 不是 `Sendable`，直接带出 actor 会触发并发警告。
enum LiveMapper {
  // MARK: - 目录

  /// 映射一张直播间卡片。
  static func room(_ room: LiveRoom) -> LiveRoomModel {
    LiveRoomModel(
      id: room.roomid,
      title: room.title,
      anchorName: trimmed(room.uname),
      // 内核给三个封面字段，按封面 → 系统封面 → 主播封面的顺序取第一个合法地址。
      coverURL: [room.cover, room.system_cover, room.user_cover]
        .compactMap { $0 }
        .compactMap(httpsURL)
        .first
    )
  }

  /// 映射一个一级分区。没有子分区（拿不到 `parent`）的分区直接丢弃。
  static func area(_ section: LiveAreaSection) -> LiveAreaModel? {
    let name = trimmed(section.name)
    guard let name, let first = section.area_list?.first, first.parent > 0 else { return nil }
    return LiveAreaModel(parent: first.parent, name: name)
  }

  // MARK: - 房间头部

  /// 映射直播间头部。`roomID` 用调用方的房间号，不信任响应里缺失的编号。
  static func detail(_ header: LiveRoomHeader, roomID: Int64) -> LiveRoomDetailModel {
    let anchor = header.anchor_info?.base_info
    return LiveRoomDetailModel(
      roomID: roomID,
      title: trimmed(header.room_info?.title),
      anchorName: trimmed(anchor?.uname),
      anchorAvatarURL: anchor?.face.flatMap(httpsURL),
      coverURL: header.room_info?.cover.flatMap(httpsURL),
      watchedText: trimmed(header.watched_show?.text_large)
    )
  }

  // MARK: - 弹幕

  /// 映射一行弹幕。昵称缺失时留空串（内核已用 `UID x` 兜底过一部分）。
  static func chat(_ line: LiveLine) -> LiveChatLineModel {
    LiveChatLineModel(
      id: line.id.uuidString,
      name: line.name,
      text: line.text,
      // 醒目留言两种标记都认：`paidID` 是结构化来源，`highlight` 是历史接口的兜底。
      isSuperChat: line.paidID != nil || line.highlight
    )
  }

  // MARK: - 私有

  /// 去首尾空白；空串按 nil 处理，避免界面出现空白行。
  private static func trimmed(_ value: String?) -> String? {
    guard let value else { return nil }
    let text = value.trimmingCharacters(in: .whitespacesAndNewlines)
    return text.isEmpty ? nil : text
  }
}

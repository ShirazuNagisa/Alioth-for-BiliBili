import Foundation

/// 直播目录的一页。
public struct LiveRoomPage: Sendable, Equatable {
  public let items: [LiveRoomModel]
  /// 下一页页码；nil 表示没有下一页。由适配层从内核 `Page.next` 原样解析，
  /// 视图不要自己自增。
  public let nextPage: Int?

  public init(items: [LiveRoomModel] = [], nextPage: Int? = nil) {
    self.items = items
    self.nextPage = nextPage
  }

  public static let empty = LiveRoomPage()
}

/// 直播目录数据源。
///
/// 实现方（App 适配层）内部包内核 `BiliAPI.rooms(area:child:page:)` 与
/// `liveAreaSections`：身份选择、签名、内核模型映射都留在适配层。
/// 抛出的错误原文（`error.localizedDescription`）可直接展示。
///
/// 已知约束：
/// - 推荐流与分区流在内核里是两条路径、两种账号身份（`.recommend` 与 `.main`），
///   适配层原样调用即可，不要自己拼参数；
/// - 一级分区走移动端接口，需要移动端授权，失败时调用方**隐藏 chips**，不要伪造分区。
@MainActor
public protocol LiveService: AnyObject {
  /// 推荐流一页（`area == nil`）。
  func recommended(page: Int) async throws -> LiveRoomPage
  /// 指定一级分区的一页。
  func rooms(parent: Int, page: Int) async throws -> LiveRoomPage
  /// 一级分区列表；失败直接抛错，由调用方决定隐藏。
  func areas() async throws -> [LiveAreaModel]
}

/// 直播间头部信息数据源。
///
/// 打开房间时与取流并发请求；失败不影响播放，界面退回列表带入的
/// `LiveRoomModel`（可能没有主播头像 / 观看人数）。
@MainActor
public protocol LiveRoomService: AnyObject {
  /// - Parameter viewer: 当前账号 UID；游客传空串（内核用 `expectedAccount` 校验）。
  func header(roomID: Int64, viewer: String) async throws -> LiveRoomDetailModel
}

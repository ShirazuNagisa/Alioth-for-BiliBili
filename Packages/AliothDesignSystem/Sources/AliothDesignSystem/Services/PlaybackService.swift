import UIKit

/// 一次播放请求。
public struct PlaybackRequest: Sendable, Equatable {
  public let bvid: String
  public let cid: Int64
  public let aid: Int64?
  /// 锁屏 / 控制中心显示的标题。
  public let title: String
  public let author: String?
  public let coverURL: URL?
  /// 起播位置；nil 表示由适配层按进度记忆决定。
  public let startSeconds: TimeInterval?

  public init(
    bvid: String, cid: Int64, aid: Int64? = nil, title: String, author: String? = nil,
    coverURL: URL? = nil, startSeconds: TimeInterval? = nil
  ) {
    self.bvid = bvid
    self.cid = cid
    self.aid = aid
    self.title = title
    self.author = author
    self.coverURL = coverURL
    self.startSeconds = startSeconds
  }
}

/// 清晰度选项。`id` 是内核的 qn。
public struct PlaybackQuality: Identifiable, Hashable, Sendable {
  public let id: Int
  public let label: String

  public init(id: Int, label: String) {
    self.id = id
    self.label = label
  }
}

/// 播放器状态快照。
public struct PlaybackState: Sendable, Equatable {
  public var isReady = false
  public var isPlaying = false
  public var currentTime: TimeInterval = 0
  public var duration: TimeInterval = 0
  public var bufferedTime: TimeInterval = 0
  public var rate: Double = 1
  public var volume: Float = 1
  public var isMuted = false
  /// 正在切换清晰度 / 音轨。
  public var isSwitching = false
  public var quality: PlaybackQuality?
  public var availableQualities: [PlaybackQuality] = []
  public var pictureSize: CGSize = .zero
  public var errorMessage: String?

  public init() {}
}

/// 播放器服务。实现方包内核 `PlayerModel`（`@MainActor ObservableObject`）。
///
/// 已知约束（实现方必须处理）：
/// - 内核 `PlayerModel` 没有 `deinit` 清理，**离开页面必须显式 `stop()`**。
/// - `seconds` 走内核独立的 `progress` 对象，**只订阅 `PlayerModel.objectWillChange`
///   不会刷新**，`states()` 必须把两者都桥接进来。
/// - 清晰度切换必须走 `changeQuality(_:manualVideo:)`，给 `quality` 赋值不会切轨。
/// - 锁屏 / 控制中心由内核 `SystemMediaControls` 在 `load` 时自动绑定，**不要重复实现**；
///   代价是播放中改不了锁屏标题。
@MainActor
public protocol PlaybackService: AnyObject {
  /// 承载面：mpv drawable host 或 AVPlayerLayer 容器。
  /// 视图用 `UIViewRepresentable` 包一层，**必须给显式 frame**（宿主没有固有尺寸）。
  func makeSurface() -> UIView

  func load(_ request: PlaybackRequest) async
  func stop()
  /// 页面真正离开：停止并释放内核的播放页资源（`leavePlaybackPage`）。
  /// 默认等同 `stop()`；实现方有更彻底的清理时覆盖。
  func leavePage()

  func togglePlay()
  func seek(to seconds: TimeInterval)
  /// 相对跳转（前后 10 秒）。
  func skip(by delta: TimeInterval)
  func setRate(_ rate: Double)
  func setVolume(_ volume: Float)
  func setMuted(_ muted: Bool)
  func selectQuality(_ quality: PlaybackQuality) async

  func snapshot() -> PlaybackState
  func states() -> AsyncStream<PlaybackState>

  /// 画中画是否可用（AVPlayer 路径需要实现方自建控制器）。
  var isPictureInPictureAvailable: Bool { get }
  func setPictureInPicture(_ active: Bool)

  /// 视频能否走 AirPlay：mpv 自绘到 `CAEAGLLayer`，**不能**；AVPlayer 可以。
  var supportsExternalVideoPlayback: Bool { get }

  /// 屏幕常亮（内核 `ScreenAwake` 没有调用点，令牌由实现方持有）。
  func setScreenAwake(_ awake: Bool)
}

extension PlaybackService {
  /// 默认就是停播；适配器会再释放内核的播放页渲染目标。
  public func leavePage() { stop() }
}

import AliothDesignSystem
import AVFoundation
import AVKit
import Combine
import UIKit

/// 契约 `PlaybackService` 的内核适配：内部只包一层 `PlayerModel`。
///
/// 内核的四个坑都在这里消化：
/// - `seconds` 走独立的 `progress` 对象，`states()` 必须同时桥接两个 `objectWillChange`；
/// - 清晰度切换必须走 `changeQuality(_:manualVideo:)`，给 `quality` 赋值不会切轨；
/// - 画中画按引擎分流（mpv 走内核 `MPVPiPSession`，AVPlayer 自建控制器）；
/// - 内核没有 `deinit` 清理，离开页面必须显式 `stop()`。
@MainActor
final class PlaybackServiceAdapter: PlaybackService, EpisodePlaybackService {
  /// 内核模型。整个适配器只包这一层，App 层不直接碰内核播放类型。
  let model = PlayerModel()

  /// 弹幕层的只读入口（阶段 3）：叠加层需要 `bullets` / `revision` / `engine` / `bulletInspector`，
  /// 发送成功后要用同一实例回填 `didPost`。视图层只读，不持有或替换内核模型。
  var danmakuModel: PlayerModel { model }

  /// 同一 slot 下的宿主共享一个 mpv drawable：内联宿主与全屏宿主之间因此可以无损交接画面，
  /// 旧宿主离开窗口时内核把 drawable 交给同 slot 的下一个宿主。
  private let slot = "alioth.player.surface"

  /// 屏幕常亮令牌（内核 `ScreenAwake` 没有调用点，令牌由适配层持有）。
  private let awakeToken = UUID()

  private weak var playerLayerView: PlayerLayerView?
  private var pipController: AVPictureInPictureController?
  private var pipDelegate: PlayerPictureInPictureDelegate?

  init() {}

  // MARK: - 承载面

  func makeSurface() -> UIView {
    if let mpv = model.engine as? MPVPlayer {
      // 宿主没有固有尺寸，视图侧必须给显式 frame。
      return MPVVideoSurface.Host(player: mpv, slot: slot, gravity: "fit")
    }
    let view = PlayerLayerView()
    view.player = model.engine as? AVPlayer
    playerLayerView = view
    return view
  }

  // MARK: - 加载 / 停止

  func load(_ request: PlaybackRequest) async {
    let account = try? await AccountJar.shared.current()?.id
    let start = request.startSeconds ?? PlaybackMemory.resumeSeconds(cid: request.cid, account: account)
    await model.load(
      request.bvid,
      cid: request.cid,
      aid: request.aid,
      start: start,
      mediaTitle: SystemMediaTitle(
        title: request.title, artist: request.author, cover: request.coverURL)
    )
  }

  /// 番剧 / 影视选集：走内核 `PlayerModel.loadEpisode`，由它处理取流、
  /// `.role(.video)` 身份、字幕、弹幕与历史记录。
  func loadEpisode(_ episode: PlaybackEpisode) async {
    await model.loadEpisode(
      episode.episode,
      course: false,
      playNow: true,
      seasonType: episode.seasonType,
      seasonID: episode.seasonID
    )
  }

  func stop() {
    setPictureInPicture(false)
    ScreenAwake.shared.hold(awakeToken, false)
    model.stop()
  }

  /// 详情页真正离开时调用：比 `stop()` 多做一次内核的页面释放（丢弃 mpv 渲染目标）。
  /// 只在不会再回到这个播放器时调用；`stop()` 之后仍可重新 `load`。
  func leavePage() {
    setPictureInPicture(false)
    ScreenAwake.shared.hold(awakeToken, false)
    model.leavePlaybackPage()
  }

  // MARK: - 传输控制

  func togglePlay() { model.toggle() }

  func seek(to seconds: TimeInterval) { model.seek(seconds) }

  /// 相对跳转。走 `seek` 而不是内核的 `quickSeek`：后者会强制恢复播放，
  /// 暂停时点「后退 10 秒」不该把视频放起来。
  func skip(by delta: TimeInterval) {
    guard delta.isFinite, model.duration > 0 else { return }
    let current = model.engine.currentTime().seconds
    let base = current.isFinite ? current : model.seconds
    model.seek(min(model.duration, max(0, base + delta)))
  }

  func setRate(_ rate: Double) {
    guard rate.isFinite, rate > 0 else { return }
    model.rate = Float(rate)
  }

  func setVolume(_ volume: Float) { model.engine.presentationVolume = volume }

  func setMuted(_ muted: Bool) { model.engine.isMuted = muted }

  /// 给 `quality` 赋值不会切轨，必须走 `changeQuality(_:manualVideo:)`。
  func selectQuality(_ quality: PlaybackQuality) async {
    await model.changeQuality(quality.id, manualVideo: true)
  }

  // MARK: - 状态

  func snapshot() -> PlaybackState {
    var state = PlaybackState()
    state.isReady = model.ready
    state.isPlaying = model.playing
    state.currentTime = model.seconds
    state.duration = model.duration
    state.bufferedTime = model.bufferSeconds
    state.rate = Double(model.rate)
    state.volume = model.engine.presentationVolume
    state.isMuted = model.engine.isMuted
    state.isSwitching = model.switching
    state.quality = model.quality > 0 ? PlaybackQuality(id: model.quality, label: Self.label(model.quality)) : nil
    state.availableQualities = model.availableQualities.map {
      PlaybackQuality(id: $0, label: Self.label($0))
    }
    state.pictureSize = model.pictureSize
    state.errorMessage = model.error ?? model.qualityError
    return state
  }

  private static func label(_ qn: Int) -> String { StreamQuality.name(qn) }

  /// 把内核的两个 `objectWillChange` 合成一条流。
  ///
  /// 只订阅 `PlayerModel.objectWillChange` 不会刷新进度：`seconds` 走独立的
  /// `progress` 对象。`objectWillChange` 在变更**之前**发出，所以取值必须让出一轮。
  func states() -> AsyncStream<PlaybackState> {
    AsyncStream { continuation in
      let box = SubscriptionBox()
      box.store(
        Publishers.Merge(
          model.objectWillChange.map { _ in () },
          model.progress.objectWillChange.map { _ in () }
        )
        .sink { [weak self] _ in
          Task { @MainActor [weak self] in
            guard let self else { return }
            continuation.yield(self.snapshot())
          }
        })
      continuation.onTermination = { _ in box.cancel() }
      continuation.yield(snapshot())
    }
  }

  // MARK: - 画中画

  var isPictureInPictureAvailable: Bool {
    guard AVPictureInPictureController.isPictureInPictureSupported() else { return false }
    if model.engine is MPVPlayer {
      // mpv 的会话由承载面挂到窗口时建立（`MPVPlayer.preparePiP(in:)`），这里只能如实报告系统能力。
      return true
    }
    return playerLayerView != nil && model.engine.nativePlayer?.currentItem != nil
  }

  func setPictureInPicture(_ active: Bool) {
    if let mpv = model.engine as? MPVPlayer {
      // 内核 `MPVPiPSession` 用同一个通知做开与关，先按当前状态过滤，避免误触发反向切换。
      guard PictureSession.shared(mpv).inPictureInPicture != active else { return }
      NotificationCenter.default.post(name: .piliStartPictureInPicture, object: mpv)
      return
    }
    guard let player = model.engine as? AVPlayer else { return }
    if active {
      if pipController == nil, let layer = playerLayerView?.playerLayer {
        let delegate = PlayerPictureInPictureDelegate(player: player)
        let controller = AVPictureInPictureController(playerLayer: layer)
        controller?.delegate = delegate
        pipDelegate = delegate
        pipController = controller
      }
      guard let controller = pipController, controller.isPictureInPicturePossible else { return }
      controller.startPictureInPicture()
    } else {
      pipController?.stopPictureInPicture()
    }
  }

  // MARK: - 投屏 / 屏幕常亮

  /// mpv 自绘到 `CAEAGLLayer`，不能走系统投屏；只有 AVPlayer 路径可以。
  var supportsExternalVideoPlayback: Bool { model.engine.supportsSystemVideo }

  func setScreenAwake(_ awake: Bool) {
    ScreenAwake.shared.hold(awakeToken, awake)
  }
}

/// `AsyncStream.onTermination` 是 `@Sendable` 闭包，不能直接捕获 `AnyCancellable`。
private final class SubscriptionBox: @unchecked Sendable {
  private var cancellable: AnyCancellable?
  func store(_ value: AnyCancellable) { cancellable = value }
  func cancel() {
    cancellable?.cancel()
    cancellable = nil
  }
}

/// AVPlayer 路径的承载面：`AVPlayerLayer` 容器，尺寸由视图侧给显式 frame。
/// 同时把退后台暂停（内核 `VideoScenePause`）绑到这个视图上。
final class PlayerLayerView: UIView {
  override class var layerClass: AnyClass { AVPlayerLayer.self }

  var playerLayer: AVPlayerLayer { layer as! AVPlayerLayer }

  var player: AVPlayer? {
    get { playerLayer.player }
    set {
      playerLayer.player = newValue
      playerLayer.videoGravity = .resizeAspect
    }
  }

  override func layoutSubviews() {
    super.layoutSubviews()
    playerLayer.frame = bounds
  }

  override func didMoveToWindow() {
    super.didMoveToWindow()
    VideoScenePause.shared.bind(self, player: player)
  }
}

/// AVPlayer 路径的画中画回调：进出时通知内核 `VideoTransport.pip`，
/// 让内核同步后台播放策略与弹幕降级。
private final class PlayerPictureInPictureDelegate: NSObject,
  AVPictureInPictureControllerDelegate
{
  private weak var player: AVPlayer?

  init(player: AVPlayer) {
    self.player = player
    super.init()
  }

  func pictureInPictureControllerWillStartPictureInPicture(
    _ controller: AVPictureInPictureController
  ) {
    let player = player
    MainActor.assumeIsolated { VideoTransport.pip(player, true) }
  }

  func pictureInPictureControllerDidStopPictureInPicture(
    _ controller: AVPictureInPictureController
  ) {
    let player = player
    MainActor.assumeIsolated { VideoTransport.pip(player, false) }
  }

  func pictureInPictureController(
    _ controller: AVPictureInPictureController,
    failedToStartPictureInPictureWithError error: Error
  ) {
    let player = player
    MainActor.assumeIsolated { VideoTransport.pip(player, false) }
  }
}

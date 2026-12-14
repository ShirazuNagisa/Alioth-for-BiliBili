import AliothDesignSystem
import Foundation
import Observation
import UIKit

/// 手势反馈 HUD（seek 目标 / 亮度 / 音量）。
struct PlayerHUD: Equatable {
  enum Kind: Equatable { case seek, brightness, volume }

  let kind: Kind
  let value: Double
  let total: Double

  var systemImage: String {
    switch kind {
    case .seek: return "clock"
    case .brightness: return value > 0.01 ? "sun.max.fill" : "sun.min.fill"
    case .volume: return value > 0.01 ? "speaker.wave.2.fill" : "speaker.slash.fill"
    }
  }

  var text: String {
    switch kind {
    case .seek: return DurationFormatter.string(from: value) + " / " + DurationFormatter.string(from: total)
    case .brightness, .volume: return Int((value * 100).rounded()).formatted() + "%"
    }
  }
}

/// 播放器状态机。只依赖契约 `PlaybackService`，因此 `#Preview` 可以用 mock 完全脱离内核。
///
/// 手势的**判定**全部复用内核纯函数（`PlayerSlide` / `PlayerTouchZone`），这里只负责把
/// 判定结果变成命令与 HUD。
@MainActor
@Observable
final class VideoPlayerViewModel {
  /// App 级播放会话：画面可以换宿主，播放器本身不随页面销毁。
  let session: PlaybackSession
  /// 承载面要用同一个服务实例创建宿主（内联、全屏、mini player 靠 slot 交接 drawable）。
  let service: any PlaybackService
  /// 弹幕设置（`dm.*` / `video.danmaku.enabled`）。整场播放共享一份，设置页与叠加层都读写它。
  let danmakuPreferences = DanmakuPreferences.shared

  /// 状态唯一事实源是 `PlaybackSession`；这里不再单独订阅 `service.states()`，
  /// 否则同一份内核状态会被两条 AsyncStream 各桥接一次。
  var state: PlaybackState { session.state }
  /// 当前播放请求，错误态的「重试」用它重放。
  private(set) var request: PlaybackRequest?
  /// 当前番剧选集；与 `request` 互斥。
  private(set) var episode: PlaybackEpisode?
  /// 拖动进度条 / 手势 seek 期间显示的位置；nil 表示跟随后台进度。
  var scrubbing: TimeInterval?
  /// 控制层显隐。
  var showsControls = true
  private(set) var isFullscreen = false
  /// 全屏是不是设备旋转触发的（旋转进全屏后，转回竖屏才自动退出）。
  private(set) var fullscreenFromRotation = false
  /// 长按两倍速中。
  private(set) var isBoosting = false
  /// 弹幕开关。背后是 `video.danmaku.enabled`：关闭时叠加层隐藏，内核也会停止拉取分段。
  var danmakuEnabled: Bool {
    get { danmakuPreferences.isEnabled }
    set { danmakuPreferences.isEnabled = newValue }
  }
  /// 弹幕设置 / 发送面板的呈现状态。放在模型上，控制层自动隐藏时不会把 sheet 一起收掉。
  var showsDanmakuSettings = false
  var showsDanmakuComposer = false
  /// 手势 HUD。
  private(set) var hud: PlayerHUD?
  /// 控制层自动隐藏的计时。
  private var hideTask: Task<Void, Never>?
  private var boostRestoreRate: Double = 1
  /// VoiceOver 打开时禁止控制层自动隐藏，否则播放器会变成无控件空壳。
  private var autoHideSuppressed = false

  private var seekOrigin: TimeInterval = 0
  private var seekDetents: SlideDetents?
  private var levelTracker: PlayerSlide.LevelTracker?
  private var levelDetents: SlideDetents?

  init(session: PlaybackSession) {
    self.session = session
    self.service = session.service
  }

  // MARK: - 生命周期

  /// 加载并开始消费状态流。
  ///
  /// 会话层的 `load` 负责去重：mini player 点回详情、退出全屏后 `.task` 重跑，
  /// 同一个请求且已就绪时不会从头再放。
  func load(_ request: PlaybackRequest, from tab: RootTab?) async {
    if self.request == request, state.isReady {
      await session.load(request, from: tab)
      return
    }
    self.request = request
    self.episode = nil
    await session.load(request, from: tab)
    revealControls()
  }

  /// 番剧 / 影视选集：走同一份会话与播放器，播放页无需另建承载面。
  func loadEpisode(_ episode: PlaybackEpisode, from tab: RootTab?) async {
    self.request = nil
    self.episode = episode
    await session.loadEpisode(episode, from: tab)
    revealControls()
  }

  /// 错误态重试：按原请求重新加载。
  func reload() async {
    guard request != nil || episode != nil else { return }
    await session.reload()
    revealControls()
  }

  /// 页面离开：只停这个宿主的观察与计时，**不 stop 会话**。
  /// 内核播放页由 `PlaybackSession.stop()` 在用户关闭 mini player 时释放。
  func teardown() {
    hideTask?.cancel()
    hideTask = nil
    scrubbing = nil
    hud = nil
    showsControls = true
  }


  // MARK: - 传输命令

  func togglePlay() {
    service.togglePlay()
    revealControls()
  }

  func seek(to seconds: TimeInterval) {
    guard seconds.isFinite else { return }
    service.seek(to: seconds)
  }

  func skip(by delta: TimeInterval) {
    service.skip(by: delta)
    revealControls()
  }

  func setRate(_ rate: Double) { service.setRate(rate) }

  func setVolume(_ volume: Float) { service.setVolume(volume) }

  func selectQuality(_ quality: PlaybackQuality) async {
    await service.selectQuality(quality)
    revealControls()
  }

  func toggleDanmaku() { danmakuEnabled.toggle() }

  /// 打开发送面板；播放不暂停，progress 在真正发送时取当时的播放位置。
  func presentDanmakuComposer() {
    showsDanmakuComposer = true
    revealControls()
  }

  /// 打开设置面板。
  func presentDanmakuSettings() {
    showsDanmakuSettings = true
    revealControls()
  }

  /// 弹幕渲染 / 发送所需的只读内核模型；预览与 mock 服务没有它，叠加层自然隐藏。
  var danmakuModel: PlayerModel? {
    (service as? PlaybackServiceAdapter)?.danmakuModel
  }

  /// 发送视频弹幕：未登录先抛「请先登录」；成功后构造 `Bullet` 回填给内核。
  /// - Parameters 与内核 `BiliAPI.postDanmaku` 对齐（本阶段不暴露 VIP 渐变）。
  func sendDanmaku(text: String, mode: Int, color: Int, fontSize: Int) async throws {
    guard let request else { throw ServiceError("播放器尚未就绪") }
    guard let player = danmakuModel else { throw ServiceError("当前播放器不支持发送弹幕") }
    guard let identity = try await AccountJar.shared.current(.role(.main)) else {
      throw ServiceError("请先登录")
    }
    let now = player.engine.currentTime().seconds
    let seconds = now.isFinite && now >= 0 ? now : state.currentTime
    let dmid = try await BiliAPI.shared.postDanmaku(
      bvid: request.bvid, cid: request.cid, text: text, time: seconds,
      mode: mode, color: color, fontSize: fontSize, owner: identity.id)
    let bullet = Bullet(
      time: seconds, mode: mode, rgb: color, text: text, fontSize: Double(fontSize),
      sender: DanmakuStyle.senderHash(identity.id), entryID: dmid)
    player.didPost(bullet, cid: request.cid)
  }

  // MARK: - 控制层

  func toggleControls() {
    if showsControls {
      showsControls = false
      hideTask?.cancel()
    } else {
      revealControls()
    }
  }

  /// 播放状态由会话唯一推送；起播时重新排一次自动隐藏。
  func handlePlayingChange(_ playing: Bool) {
    guard playing else { return }
    revealControls()
  }

  /// 显示控制层，并在播放中自动隐藏。
  func revealControls(autoHide: Bool = true) {
    showsControls = true
    hideTask?.cancel()
    hideTask = nil
    guard autoHide, state.isPlaying else { return }
    scheduleHide()
  }

  /// 打开 VoiceOver 时让控制层常驻；关闭后恢复正常的 3.5 秒自动隐藏。
  func setAutoHideSuppressed(_ suppressed: Bool) {
    guard autoHideSuppressed != suppressed else { return }
    autoHideSuppressed = suppressed
    if suppressed {
      revealControls(autoHide: false)
    } else if showsControls {
      scheduleHide()
    }
  }

  private func scheduleHide() {
    guard !autoHideSuppressed else { return }
    hideTask?.cancel()
    hideTask = Task { [weak self] in
      do { try await Task.sleep(for: .seconds(3.5)) } catch { return }
      guard let self, self.state.isPlaying else { return }
      self.showsControls = false
    }
  }

  // MARK: - 全屏

  func enterFullscreen(fromRotation: Bool) {
    guard !isFullscreen else { return }
    isFullscreen = true
    fullscreenFromRotation = fromRotation
    session.setFullscreen(true)
  }

  func exitFullscreen() {
    guard isFullscreen else { return }
    isFullscreen = false
    fullscreenFromRotation = false
    session.setFullscreen(false)
  }

  /// 设备旋转：横屏进全屏；由旋转进的全屏，转回竖屏时退出。
  func handleDeviceOrientation(_ orientation: UIDeviceOrientation) {
    if orientation.isLandscape {
      enterFullscreen(fromRotation: true)
    } else if orientation.isPortrait, isFullscreen, fullscreenFromRotation {
      exitFullscreen()
    }
  }

  // MARK: - 手势：单击 / 双击

  func handleTap(count: Int, x: Double, width: Double) {
    switch count {
    case 1:
      toggleControls()
    default:
      switch PlayerTouchZone.doubleTap(x, width: width) {
      case .back: skip(by: -10)
      case .forward: skip(by: 10)
      case .center: togglePlay()
      }
    }
  }

  // MARK: - 手势：滑动

  /// 滑动开始：按内核 `PlayerSlide.axis` 判定轴向，未判定出来之前不做任何事。
  func beginSlide(axis: PlayerSlide.Axis, dy: Double, height: Double) {
    switch axis {
    case .seek:
      seekOrigin = state.currentTime
      seekDetents = SlideDetents()
    case .brightness, .volume:
      let start: Double
      if axis == .brightness {
        start = Double(PlayerOrientation.currentBrightness)
      } else {
        start = Double(state.volume)
      }
      levelTracker = PlayerSlide.LevelTracker(start: start, brightness: axis == .brightness)
      levelDetents = SlideDetents()
      updateLevelSlide(axis: axis, dy: dy, height: height)
    case .fullscreen:
      break
    }
  }

  /// 滑动中。`dy` 是向下的位移（正数向下），内核的曲线按**向上**行程算。
  func updateSlide(axis: PlayerSlide.Axis, dx: Double, dy: Double, width: Double, height: Double) {
    switch axis {
    case .seek:
      guard width > 0, state.duration > 0 else { return }
      let span = PlayerSlide.seekSpan(duration: state.duration)
      let target = min(state.duration, max(0, seekOrigin + dx / width * span))
      scrubbing = target
      hud = PlayerHUD(kind: .seek, value: target, total: state.duration)
      seekDetents?.move(target / state.duration, origin: seekOrigin / state.duration)
    case .brightness, .volume:
      updateLevelSlide(axis: axis, dy: dy, height: height)
    case .fullscreen:
      break
    }
  }

  private func updateLevelSlide(axis: PlayerSlide.Axis, dy: Double, height: Double) {
    guard height > 0, var tracker = levelTracker else { return }
    let progress = -dy / height
    let level = tracker.level(progress)
    levelTracker = tracker
    switch axis {
    case .brightness:
      PlayerOrientation.setBrightness(CGFloat(level))
      hud = PlayerHUD(kind: .brightness, value: level, total: 1)
    case .volume:
      service.setVolume(Float(level))
      hud = PlayerHUD(kind: .volume, value: level, total: 1)
    default:
      return
    }
    levelDetents?.move(level)
  }

  /// 滑动结束。`cancelled` 时丢弃 seek（内核 `PlayerSlide.cancelsSeek` 的「松开手指，取消进退」）。
  func endSlide(axis: PlayerSlide.Axis, cancelled: Bool) {
    switch axis {
    case .seek:
      if !cancelled, let target = scrubbing { seek(to: target) }
      scrubbing = nil
      seekDetents?.finish()
      seekDetents = nil
    case .brightness, .volume:
      levelTracker = nil
      levelDetents?.finish()
      levelDetents = nil
    case .fullscreen:
      break
    }
    hud = nil
  }

  /// 内核的取消区域：手指落在画面上方 30% 且贴左右 10% 时，松开不跳转。
  func cancelsSeek(at point: CGPoint, size: CGSize) -> Bool {
    PlayerSlide.cancelsSeek(point, size: size)
  }

  // MARK: - 手势：长按两倍速

  func setBoosting(_ boosting: Bool) {
    guard boosting != isBoosting else { return }
    if boosting {
      boostRestoreRate = state.rate > 0 ? state.rate : 1
      service.setRate(2)
      isBoosting = true
    } else {
      service.setRate(boostRestoreRate)
      isBoosting = false
    }
  }

  // MARK: - 派生值

  var displayedTime: TimeInterval { scrubbing ?? state.currentTime }

  var isBuffering: Bool { state.isSwitching || (!state.isReady && state.errorMessage == nil) }
}

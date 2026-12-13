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
  /// 承载面要用同一个服务实例创建宿主（内联与全屏各一个，靠 slot 交接 drawable）。
  let service: any PlaybackService

  private(set) var state = PlaybackState()
  /// 当前播放请求，错误态的「重试」用它重放。
  private(set) var request: PlaybackRequest?
  /// 拖动进度条 / 手势 seek 期间显示的位置；nil 表示跟随后台进度。
  var scrubbing: TimeInterval?
  /// 控制层显隐。
  var showsControls = true
  private(set) var isFullscreen = false
  /// 全屏是不是设备旋转触发的（旋转进全屏后，转回竖屏才自动退出）。
  private(set) var fullscreenFromRotation = false
  /// 长按两倍速中。
  private(set) var isBoosting = false
  /// 弹幕开关。阶段 3 接入弹幕渲染，本阶段只保留控件位。
  var danmakuEnabled = true
  /// 手势 HUD。
  private(set) var hud: PlayerHUD?
  /// 占位动作的提示（弹幕设置等）。
  var placeholderNotice: String?
  /// 控制层自动隐藏的计时。
  private var hideTask: Task<Void, Never>?
  private var observing: Task<Void, Never>?
  private var boostRestoreRate: Double = 1

  private var seekOrigin: TimeInterval = 0
  private var seekDetents: SlideDetents?
  private var levelTracker: PlayerSlide.LevelTracker?
  private var levelDetents: SlideDetents?

  init(service: any PlaybackService) {
    self.service = service
  }

  // MARK: - 生命周期

  /// 加载并开始消费状态流。
  ///
  /// 全屏模态收起后 SwiftUI 会重新执行 `.task`；同一个请求且已经起播时直接忽略，
  /// 否则退出全屏会把视频从头再加载一次。
  func load(_ request: PlaybackRequest) async {
    if self.request == request, state.isReady { return }
    self.request = request
    observe()
    await service.load(request)
    revealControls()
  }

  /// 错误态重试：按原请求重新加载。
  func reload() async {
    guard let request else { return }
    await load(request)
  }

  /// 离开播放页：内核没有 `deinit` 清理，必须显式停。
  func teardown() {
    hideTask?.cancel()
    hideTask = nil
    observing?.cancel()
    observing = nil
    service.setScreenAwake(false)
    service.leavePage()
    state = PlaybackState()
    scrubbing = nil
    hud = nil
    showsControls = true
  }

  private func observe() {
    guard observing == nil else { return }
    let stream = service.states()
    observing = Task { [weak self] in
      for await next in stream {
        guard let self else { break }
        self.apply(next)
      }
    }
  }

  private func apply(_ next: PlaybackState) {
    let wasPlaying = state.isPlaying
    state = next
    guard wasPlaying != next.isPlaying else { return }
    service.setScreenAwake(next.isPlaying)
    // 起播那一刻控制层还在，重新排一次自动隐藏。
    if next.isPlaying { scheduleHide() }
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

  /// 阶段 3 的占位动作：保留控件位，点进去先给出明确说明。
  func requestDanmakuSettings() {
    placeholderNotice = "弹幕设置将在后续版本接入"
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

  /// 显示控制层，并在播放中自动隐藏。
  func revealControls(autoHide: Bool = true) {
    showsControls = true
    hideTask?.cancel()
    hideTask = nil
    guard autoHide, state.isPlaying else { return }
    scheduleHide()
  }

  private func scheduleHide() {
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
  }

  func exitFullscreen() {
    guard isFullscreen else { return }
    isFullscreen = false
    fullscreenFromRotation = false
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

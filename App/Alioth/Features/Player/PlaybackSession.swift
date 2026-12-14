import AliothDesignSystem
import Foundation
import Observation
import SwiftUI

/// 迷你播放器设置。默认开启，和当前交付的行为一致。
enum MiniPlayerSettings {
  static let key = "video.miniPlayer.enabled"
  static var isEnabledByDefault: Bool { true }
}

/// App 级播放会话。
///
/// 播放器比页面活得久：详情页、mini player 都只是它的“画面宿主”，
/// 靠内核 `MPVVideoSurface` 的 slot 交接画面。
/// - 开启迷你播放器：退出详情时继续播放，播放器收进 mini player；
/// - 关闭迷你播放器：退出详情时收回到进入位置，并停止播放。
@MainActor
@Observable
final class PlaybackSession {
  /// 全 App 唯一的播放服务。弹幕层通过 `as? PlaybackServiceAdapter` 取内核模型。
  let service: any PlaybackService
  private(set) var request: PlaybackRequest?
  /// 番剧 / 影视选集；与 `request` 互斥。选集的 mini player 暂不挂载。
  private(set) var episode: PlaybackEpisode?
  private(set) var state = PlaybackState()
  /// 详情页是否真正在屏幕上（全屏宿主不算）。
  private(set) var isDetailVisible = false
  /// 全屏宿主是否在屏幕上。
  private(set) var isFullscreen = false
  /// 开始播放时所在的 Tab。
  private(set) var originTab: RootTab?
  /// 视频详情是否以全屏层展开（mini player / 首页卡片都会走这里）。
  private(set) var isDetailExpanded = false
  /// 详情是从哪个 frame 展开的（卡片封面或 mini player 画面）。
  private(set) var detailOriginFrame: CGRect = .zero
  /// mini player 实时画面的全局 frame。
  private(set) var miniVideoFrame: CGRect = .zero
  /// 迷你播放器开关（设置页可改）。
  private(set) var miniPlayerEnabled: Bool

  private var observing: Task<Void, Never>?

  init(service: any PlaybackService) {
    self.service = service
    self.miniPlayerEnabled =
      UserDefaults.standard.object(forKey: MiniPlayerSettings.key) as? Bool
      ?? MiniPlayerSettings.isEnabledByDefault
  }

  // MARK: - 派生状态

  var isActive: Bool { request != nil || episode != nil }

  /// 锁屏 / mini player 的展示信息。
  var mediaTitle: String { request?.title ?? episode?.title ?? "" }
  var mediaAuthor: String? { request?.author ?? episode?.seasonTitle }
  var mediaCoverURL: URL? { request?.coverURL ?? episode?.coverURL }

  /// mini player 是否应该挂在标签栏上。
  /// 详情展开时它仍然存在（只用于测量 frame / 承接 drawable），只是视觉上隐藏。
  /// 番剧选集暂不挂 mini player（收起/返回时直接停止）。
  var isMiniPlayerMounted: Bool { request != nil && miniPlayerEnabled }

  /// 详情收起时播放器缩向哪里：开启迷你播放器 → mini player；关闭 → 进入位置。
  var detailCollapseFrame: CGRect {
    miniPlayerEnabled ? miniVideoFrame : detailOriginFrame
  }

  /// 播完了（没有队列，停在最后一帧等用户重播/关闭）。
  var hasEnded: Bool {
    guard state.duration > 0 else { return false }
    return state.currentTime >= state.duration - 0.6 && !state.isPlaying
  }

  var progress: Double {
    guard state.duration > 0 else { return 0 }
    return min(1, max(0, state.currentTime / state.duration))
  }

  // MARK: - 生命周期

  func load(_ request: PlaybackRequest, from tab: RootTab?) async {
    let isNewVideo = self.request?.bvid != request.bvid || self.request?.cid != request.cid
    if let tab, isNewVideo || originTab == nil { originTab = tab }
    if self.request == request, state.isReady { return }
    if isNewVideo || episode != nil { state = PlaybackState() }
    self.episode = nil
    self.request = request
    observe()
    await service.load(request)
  }

  /// 播放一集番剧 / 影视。与视频请求互斥，走 `EpisodePlaybackService`。
  func loadEpisode(_ episode: PlaybackEpisode, from tab: RootTab?) async {
    if let tab { originTab = tab }
    request = nil
    self.episode = episode
    state = PlaybackState()
    observe()
    guard let service = service as? EpisodePlaybackService else {
      state.errorMessage = "当前播放服务不支持番剧选集"
      return
    }
    await service.loadEpisode(episode)
  }

  func reload() async {
    if let episode, let service = service as? EpisodePlaybackService {
      observe()
      await service.loadEpisode(episode)
      return
    }
    guard let request else { return }
    observe()
    await service.load(request)
  }

  /// 用户主动关闭 / 关闭迷你播放器后的收起：释放内核播放页，清空会话。
  func stop() {
    observing?.cancel()
    observing = nil
    service.setScreenAwake(false)
    service.leavePage()
    state = PlaybackState()
    request = nil
    episode = nil
    isDetailVisible = false
    isFullscreen = false
    isDetailExpanded = false
    detailOriginFrame = .zero
    originTab = nil
  }

  func setDetailVisible(_ visible: Bool) {
    isDetailVisible = visible
  }

  func setFullscreen(_ value: Bool) {
    isFullscreen = value
  }

  /// 打开视频详情。`frame` 是卡片封面或 mini player 画面的全局 frame。
  func expandDetail(request: PlaybackRequest, from frame: CGRect) {
    self.request = request
    detailOriginFrame = frame
    isDetailExpanded = true
  }

  /// 从 mini player 点开详情。
  func expandDetailFromMini() {
    guard let request else { return }
    expandDetail(request: request, from: miniVideoFrame)
  }

  /// 收起视频详情。
  ///
  /// 开启迷你播放器：会话继续，播放器缩向 mini player；
  /// 关闭迷你播放器：播放器缩回进入位置，然后停止播放。
  func collapseDetail() {
    isDetailExpanded = false
    if !miniPlayerEnabled { stop() }
    detailOriginFrame = .zero
  }

  /// 设置页开关。
  func setMiniPlayerEnabled(_ enabled: Bool) {
    guard enabled != miniPlayerEnabled else { return }
    miniPlayerEnabled = enabled
    UserDefaults.standard.set(enabled, forKey: MiniPlayerSettings.key)
    // 关掉时如果正停在 mini player，直接结束这次播放。
    if !enabled, request != nil, !isDetailExpanded {
      stop()
    }
  }

  /// mini player 的实时画面 frame 变化时记录，展开/收起动画用。
  func setMiniVideoFrame(_ frame: CGRect) {
    guard frame.width > 0, frame.height > 0 else { return }
    miniVideoFrame = frame
  }

  // MARK: - 传输

  func togglePlay() {
    service.togglePlay()
  }

  func replay() {
    service.seek(to: 0)
    if !state.isPlaying { service.togglePlay() }
  }

  // MARK: - 状态流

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
    if wasPlaying != next.isPlaying {
      service.setScreenAwake(next.isPlaying)
    }
  }
}

// MARK: - 环境注入

private struct PlaybackSessionKey: EnvironmentKey {
  static var defaultValue: PlaybackSession? { nil }
}

extension EnvironmentValues {
  var playbackSession: PlaybackSession? {
    get { self[PlaybackSessionKey.self] }
    set { self[PlaybackSessionKey.self] = newValue }
  }
}

private struct ActiveRootTabKey: EnvironmentKey {
  static var defaultValue: RootTab { .home }
}

extension EnvironmentValues {
  var activeRootTab: RootTab {
    get { self[ActiveRootTabKey.self] }
    set { self[ActiveRootTabKey.self] = newValue }
  }
}

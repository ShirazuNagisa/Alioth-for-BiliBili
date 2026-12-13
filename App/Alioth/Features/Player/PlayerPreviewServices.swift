import AliothDesignSystem
import UIKit

/// `#Preview` 用的 mock 播放服务：完全脱离内核，`makeSurface()` 返回一个占位视图。
///
/// **只在预览里用**，不做任何真实播放；真实数据一律走 `PlaybackServiceAdapter`。
@MainActor
final class PreviewPlaybackService: PlaybackService {
  private var state = PlaybackState()
  private var continuations: [UUID: AsyncStream<PlaybackState>.Continuation] = [:]

  init() {
    state.isReady = true
    state.isPlaying = false
    state.currentTime = 75
    state.duration = 600
    state.bufferedTime = 180
    state.quality = PlaybackQuality(id: 80, label: "1080P")
    state.availableQualities = [
      PlaybackQuality(id: 116, label: "1080P60"),
      PlaybackQuality(id: 80, label: "1080P"),
      PlaybackQuality(id: 64, label: "720P"),
      PlaybackQuality(id: 32, label: "480P"),
    ]
  }

  func makeSurface() -> UIView {
    let view = UIView()
    view.backgroundColor = .secondarySystemBackground
    return view
  }

  func load(_ request: PlaybackRequest) async {
    state.isReady = true
    state.isPlaying = true
    publish()
  }

  func stop() {
    state = PlaybackState()
    publish()
  }

  func togglePlay() {
    state.isPlaying.toggle()
    publish()
  }

  func seek(to seconds: TimeInterval) {
    state.currentTime = min(max(0, seconds), state.duration)
    publish()
  }

  func skip(by delta: TimeInterval) { seek(to: state.currentTime + delta) }

  func setRate(_ rate: Double) {
    state.rate = rate
    publish()
  }

  func setVolume(_ volume: Float) {
    state.volume = volume
    publish()
  }

  func setMuted(_ muted: Bool) {
    state.isMuted = muted
    publish()
  }

  func selectQuality(_ quality: PlaybackQuality) async {
    state.quality = quality
    publish()
  }

  func snapshot() -> PlaybackState { state }

  func states() -> AsyncStream<PlaybackState> {
    let id = UUID()
    return AsyncStream { continuation in
      continuations[id] = continuation
      continuation.yield(state)
      continuation.onTermination = { [weak self] _ in
        Task { @MainActor in self?.continuations[id] = nil }
      }
    }
  }

  var isPictureInPictureAvailable: Bool { false }

  func setPictureInPicture(_ active: Bool) {}

  var supportsExternalVideoPlayback: Bool { false }

  func setScreenAwake(_ awake: Bool) {}

  private func publish() {
    for continuation in continuations.values { continuation.yield(state) }
  }
}

extension PlaybackRequest {
  /// `#Preview` 用的示例请求（示例数据，不是真实视频）。
  static let playerPreview = PlaybackRequest(
    bvid: "BV1preview001",
    cid: 101,
    aid: 1,
    title: "预览视频标题",
    author: "预览作者"
  )
}

import AliothDesignSystem
import SwiftUI

/// 可复用的播放器视图。详情页把它放在顶部 16:9 区域。
///
/// 只依赖契约 `PlaybackService`，所以 `#Preview` 可以用 mock 完全脱离内核。
struct VideoPlayerView: View {
  let request: PlaybackRequest
  let session: PlaybackSession
  @Environment(\.activeRootTab) private var activeTab
  @State private var model: VideoPlayerViewModel

  init(request: PlaybackRequest, session: PlaybackSession) {
    self.request = request
    self.session = session
    _model = State(initialValue: VideoPlayerViewModel(session: session))
  }

  var body: some View {
    PlayerStage(model: model, title: request.title, isFullscreen: false) {
      if model.isFullscreen {
        model.exitFullscreen()
      } else {
        model.enterFullscreen(fromRotation: false)
      }
    }
    .aspectRatio(Sizing.coverAspectRatio, contentMode: .fit)
    .frame(maxWidth: .infinity)
    .background(
      PlayerFullscreenPresenter(isPresented: model.isFullscreen) {
        AnyView(PlayerFullscreenView(model: model, title: request.title))
      }
      .allowsHitTesting(false)
    )
    .task { await model.load(request, from: activeTab) }
    .onChange(of: request) { _, next in
      // 详情页切换分 P：同一个播放器换请求，不重建承载面。
      Task { await model.load(next, from: activeTab) }
    }
    .onAppear {
      UIDevice.current.beginGeneratingDeviceOrientationNotifications()
      session.setDetailVisible(true)
    }
    .onDisappear {
      UIDevice.current.endGeneratingDeviceOrientationNotifications()
      // 全屏宿主是全屏模态：它盖上来时本视图也会收到 `onDisappear`。
      // 此时既不能销毁宿主（全屏共用同一个 model），也不能把详情页标记成“已离开”，
      // 否则 mini player 会在全屏里冒出来。
      if !model.isFullscreen {
        session.setDetailVisible(false)
        model.teardown()
      }
    }
    .onReceive(
      NotificationCenter.default.publisher(for: UIDevice.orientationDidChangeNotification)
    ) { _ in
      model.handleDeviceOrientation(UIDevice.current.orientation)
    }
  }
}

/// 全屏宿主里的内容：同一份舞台，全屏形态。
struct PlayerFullscreenView: View {
  let model: VideoPlayerViewModel
  let title: String

  var body: some View {
    PlayerStage(model: model, title: title, isFullscreen: true) {
      model.exitFullscreen()
    }
  }
}

#Preview("播放器") {
  VideoPlayerView(
    request: .playerPreview,
    session: PlaybackSession(service: PreviewPlaybackService()))
}

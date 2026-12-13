import AliothDesignSystem
import SwiftUI

/// 可复用的播放器视图。详情页把它放在顶部 16:9 区域。
///
/// 只依赖契约 `PlaybackService`，所以 `#Preview` 可以用 mock 完全脱离内核。
struct VideoPlayerView: View {
  let request: PlaybackRequest
  @State private var model: VideoPlayerViewModel

  init(request: PlaybackRequest, service: any PlaybackService) {
    self.request = request
    _model = State(initialValue: VideoPlayerViewModel(service: service))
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
    .task { await model.load(request) }
    .onChange(of: request) { _, next in
      // 详情页切换分 P：同一个播放器换请求，不重建承载面。
      Task { await model.load(next) }
    }
    .onAppear { UIDevice.current.beginGeneratingDeviceOrientationNotifications() }
    .onDisappear {
      UIDevice.current.endGeneratingDeviceOrientationNotifications()
      // 全屏宿主是全屏模态：它盖上来时本视图也会收到 `onDisappear`。
      // 此时不能销毁播放器，否则全屏里的同一份 model 会被 `stop()` 清空
      // （实测表现为全屏黑屏、时长归零）。真正的页面离开才销毁。
      if !model.isFullscreen { model.teardown() }
    }
    .onReceive(
      NotificationCenter.default.publisher(for: UIDevice.orientationDidChangeNotification)
    ) { _ in
      model.handleDeviceOrientation(UIDevice.current.orientation)
    }
    .alert("提示", isPresented: noticeBinding) {
      Button("好", role: .cancel) { model.placeholderNotice = nil }
    } message: {
      Text(model.placeholderNotice ?? "")
    }
  }

  private var noticeBinding: Binding<Bool> {
    Binding(
      get: { model.placeholderNotice != nil },
      set: { if !$0 { model.placeholderNotice = nil } }
    )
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
  VideoPlayerView(request: .playerPreview, service: PreviewPlaybackService())
}

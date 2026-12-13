import AliothDesignSystem
import AVKit
import SwiftUI
import UIKit

/// 承载面：把 `PlaybackService.makeSurface()` 的视图包一层。
///
/// 宿主没有固有尺寸，必须给显式 frame；宿主离开层级时释放 slot，
/// 内核会把 drawable 交给同 slot 的另一个宿主（全屏交接靠这条）。
struct PlayerSurfaceView: UIViewRepresentable {
  let service: any PlaybackService

  func makeUIView(context: Context) -> UIView {
    let view = service.makeSurface()
    // 显式初值：宿主没有固有尺寸，零尺寸会让 mpv 的 drawable 拿不到存储。
    view.frame = CGRect(x: 0, y: 0, width: 320, height: 180)
    return view
  }

  func updateUIView(_ uiView: UIView, context: Context) {
    (uiView as? MPVVideoSurface.Host)?.configure(gravity: "fit")
    uiView.setNeedsLayout()
  }

  static func dismantleUIView(_ uiView: UIView, coordinator: ()) {
    (uiView as? MPVVideoSurface.Host)?.release()
  }
}

/// AirPlay 路由选择器（系统 `AVRoutePickerView`，不手绘）。
struct AirPlayRoutePicker: UIViewRepresentable {
  /// mpv 自绘到 `CAEAGLLayer`，不能投视频；此时只让系统选音频设备。
  var prioritizesVideoDevices: Bool

  func makeUIView(context: Context) -> AVRoutePickerView {
    let picker = AVRoutePickerView()
    picker.tintColor = .white
    picker.prioritizesVideoDevices = prioritizesVideoDevices
    return picker
  }

  func updateUIView(_ uiView: AVRoutePickerView, context: Context) {
    uiView.prioritizesVideoDevices = prioritizesVideoDevices
  }
}

/// 界面方向与屏幕亮度。都用窗口场景，不读 `UIScreen.main.bounds`。
@MainActor
enum PlayerOrientation {
  /// 请求窗口场景转到指定方向。只在已经呈现的控制器允许该方向时才会真的转。
  static func request(_ mask: UIInterfaceOrientationMask) {
    guard
      let scene = UIApplication.shared.connectedScenes
        .compactMap({ $0 as? UIWindowScene })
        .first(where: { $0.activationState == .foregroundActive })
    else { return }
    scene.requestGeometryUpdate(.iOS(interfaceOrientations: mask)) { _ in }
  }

  static var currentBrightness: CGFloat {
    foregroundScene?.screen.brightness ?? 0.5
  }

  static func setBrightness(_ value: CGFloat) {
    foregroundScene?.screen.brightness = value
  }

  private static var foregroundScene: UIWindowScene? {
    UIApplication.shared.connectedScenes
      .compactMap { $0 as? UIWindowScene }
      .first { $0.activationState == .foregroundActive }
  }
}

/// 全屏宿主：`fullScreenCover` 呈现的控制器无法改 `supportedInterfaceOrientations`，
/// 所以自己呈现一个可以覆盖方向的全屏 `UIHostingController`。
@MainActor
final class PlayerFullscreenHostController: UIHostingController<AnyView> {
  override var supportedInterfaceOrientations: UIInterfaceOrientationMask { .landscape }
  override var preferredInterfaceOrientationForPresentation: UIInterfaceOrientation { .landscapeRight }
  override var prefersStatusBarHidden: Bool { true }
  override var prefersHomeIndicatorAutoHidden: Bool { true }

  override func viewDidLoad() {
    super.viewDidLoad()
    view.backgroundColor = .black
  }

  override func viewDidAppear(_ animated: Bool) {
    super.viewDidAppear(animated)
    PlayerOrientation.request(.landscape)
  }

  override func viewDidDisappear(_ animated: Bool) {
    super.viewDidDisappear(animated)
    // 宿主只允许横屏；收起后必须主动请求竖屏，否则根界面会停在横向
    // （实测点关闭后详情页仍以 874×402 布局，播放器占满整屏）。
    // 在 viewDidDisappear 发请求：此刻宿主已离开层级，根控制器才允许竖屏。
    PlayerOrientation.request(.portrait)
  }
}

/// 用 UIKit 呈现 / 收起全屏宿主。
struct PlayerFullscreenPresenter: UIViewControllerRepresentable {
  let isPresented: Bool
  let content: () -> AnyView

  func makeUIViewController(context: Context) -> UIViewController { UIViewController() }

  func updateUIViewController(_ controller: UIViewController, context: Context) {
    if isPresented, controller.presentedViewController == nil {
      let host = PlayerFullscreenHostController(rootView: content())
      host.modalPresentationStyle = .fullScreen
      controller.present(host, animated: true)
    } else if !isPresented, controller.presentedViewController != nil {
      controller.dismiss(animated: true)
    }
  }
}

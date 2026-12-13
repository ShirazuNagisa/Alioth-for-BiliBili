import AliothDesignSystem
import SwiftUI
import UIKit

/// 手势层：透明的 `UIView` + UIKit 手势识别器。
///
/// 用 UIKit 而不是 SwiftUI 手势，是因为这里需要「先按内核纯函数判定轴向，再决定做什么」，
/// 以及单击 / 双击的失败依赖（双击失败后单击才成立）。
///
/// 判定全部走内核纯函数：
/// - 轴向：`PlayerSlide.axis(dx:dy:x:width:levels:screen:)`
/// - 双击分区：`PlayerTouchZone.doubleTap(_:width:)`
/// - 取消区域：`PlayerSlide.cancelsSeek(_:size:)`
struct PlayerGestureCatcher: UIViewRepresentable {
  /// `count` 为点击次数，`point` / `size` 是手势视图内的坐标与尺寸。
  var onTap: (Int, CGPoint, CGSize) -> Void
  /// 参数依次是：轴向、手势位移、手势位置、手势视图尺寸。
  var onSlideBegan: (PlayerSlide.Axis, CGPoint, CGPoint, CGSize) -> Void
  var onSlideChanged: (PlayerSlide.Axis, CGPoint, CGPoint, CGSize) -> Void
  var onSlideEnded: (PlayerSlide.Axis, CGPoint, CGSize, Bool) -> Void
  var onLongPress: (Bool) -> Void

  func makeCoordinator() -> Coordinator { Coordinator(self) }

  func makeUIView(context: Context) -> UIView {
    let view = UIView()
    view.backgroundColor = .clear

    let double = UITapGestureRecognizer(
      target: context.coordinator, action: #selector(Coordinator.handleDoubleTap(_:)))
    double.numberOfTapsRequired = 2

    let single = UITapGestureRecognizer(
      target: context.coordinator, action: #selector(Coordinator.handleSingleTap(_:)))
    single.numberOfTapsRequired = 1
    single.require(toFail: double)

    let press = UILongPressGestureRecognizer(
      target: context.coordinator, action: #selector(Coordinator.handleLongPress(_:)))
    press.minimumPressDuration = 0.45
    press.allowableMovement = PlayerSlide.decisionDistance

    let pan = UIPanGestureRecognizer(
      target: context.coordinator, action: #selector(Coordinator.handlePan(_:)))
    pan.maximumNumberOfTouches = 1
    pan.delegate = context.coordinator

    [double, single, press, pan].forEach(view.addGestureRecognizer)
    return view
  }

  func updateUIView(_ uiView: UIView, context: Context) {
    context.coordinator.parent = self
  }

  @MainActor
  final class Coordinator: NSObject, UIGestureRecognizerDelegate {
    var parent: PlayerGestureCatcher
    private var axis: PlayerSlide.Axis?
    private var pressActive = false

    init(_ parent: PlayerGestureCatcher) {
      self.parent = parent
    }

    @objc func handleSingleTap(_ recognizer: UITapGestureRecognizer) {
      reportTap(recognizer, count: 1)
    }

    @objc func handleDoubleTap(_ recognizer: UITapGestureRecognizer) {
      reportTap(recognizer, count: 2)
    }

    private func reportTap(_ recognizer: UITapGestureRecognizer, count: Int) {
      guard let view = recognizer.view else { return }
      parent.onTap(count, recognizer.location(in: view), view.bounds.size)
    }

    @objc func handleLongPress(_ recognizer: UILongPressGestureRecognizer) {
      switch recognizer.state {
      case .began:
        pressActive = true
        parent.onLongPress(true)
      case .ended, .cancelled, .failed:
        if pressActive {
          pressActive = false
          parent.onLongPress(false)
        }
      default:
        break
      }
    }

    @objc func handlePan(_ recognizer: UIPanGestureRecognizer) {
      guard let view = recognizer.view else { return }
      let point = recognizer.location(in: view)
      let size = view.bounds.size
      switch recognizer.state {
      case .began:
        axis = nil
      case .changed:
        let translation = recognizer.translation(in: view)
        if let axis {
          parent.onSlideChanged(axis, translation, point, size)
          return
        }
        let threshold = PlayerSlide.decisionDistance
        guard abs(translation.x) >= threshold || abs(translation.y) >= threshold else { return }
        guard
          let decided = PlayerSlide.axis(
            dx: Double(translation.x), dy: Double(translation.y),
            x: Double(point.x), width: Double(size.width),
            levels: true, screen: false)
        else { return }
        axis = decided
        parent.onSlideBegan(decided, translation, point, size)
      case .ended, .cancelled, .failed:
        if let axis {
          parent.onSlideEnded(axis, point, size, recognizer.state != .ended)
        }
        axis = nil
      default:
        break
      }
    }

    /// 滑动与长按互斥：手指一动，长按就让位给滑动。
    nonisolated func gestureRecognizer(
      _ gestureRecognizer: UIGestureRecognizer,
      shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer
    ) -> Bool { false }
  }
}

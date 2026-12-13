import AVFoundation
import AliothDesignSystem
import SwiftUI
import UIKit

/// 弹幕叠加层：渲染面 + 点选面 + 轻量详情浮层。
///
/// 渲染面是内核 `BulletLayer.Surface`（不接收点击），点选面是叠在它上面的透明 UIView：
/// 只有命中弹幕（或已有选中弹幕）时才参与命中测试，空白处的触摸原样交给播放器手势层。
struct DanmakuOverlayView: View {
  let player: PlayerModel
  let preferences: DanmakuPreferences
  let isFullscreen: Bool
  /// 全屏宿主盖住内联宿主时，内联这一份不再占用共享的 inspector。
  let isActive: Bool

  @State private var model = DanmakuOverlayModel()
  @ObservedObject private var inspector: BulletInspector
  @ObservedObject private var cloud = AccountBulletRules.shared
  @Environment(\.displayScale) private var displayScale
  @Environment(\.accessibilityReduceMotion) private var reduceMotion

  /// 弹幕动画请求的帧率上限。内核会再与 `screen.maximumFramesPerSecond` 取小；
  /// 传 0 表示完全不请求高帧率（旧实现就是 0，ProMotion 上会掉到 60 Hz）。
  private static let preferredFrameRate = 120

  init(
    player: PlayerModel, preferences: DanmakuPreferences, isFullscreen: Bool, isActive: Bool
  ) {
    self.player = player
    self.preferences = preferences
    self.isFullscreen = isFullscreen
    self.isActive = isActive
    _inspector = ObservedObject(wrappedValue: player.bulletInspector)
  }

  private struct LayoutKey: Equatable {
    let size: CGSize
    let revision: UUID
    let point: Double
    let area: Double
    let blocked: String
    let style: DanmakuStyle
    let cloudRevision: UUID
    let scale: CGFloat
    let active: Bool
  }

  var body: some View {
    GeometryReader { proxy in
      let point = preferences.point(fullscreen: isFullscreen)
      ZStack {
        DanmakuSurfaceView(
          scene: isActive ? model.scene : nil, engine: player.engine,
          inspector: player.bulletInspector, fps: Self.preferredFrameRate
        )
        .opacity(preferences.opacity)
        .allowsHitTesting(false)
        .accessibilityHidden(true)

        DanmakuTapSurfaceView(
          inspector: player.bulletInspector,
          isActive: isActive && preferences.tapEnabled
        )
        .accessibilityHidden(true)

        if isActive, let pick = inspector.pick {
          DanmakuPickCard(pick: pick) {
            player.bulletInspector.clearTimeline()
          }
          .padding(.horizontal, Spacing.l)
          .padding(.bottom, 96)
          .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
          .transition(.move(edge: .bottom).combined(with: .opacity))
        }
      }
      .animation(reduceMotion ? nil : .snappy, value: inspector.pick)
      .task(
        id: LayoutKey(
          size: proxy.size, revision: model.dataRevision, point: point,
          area: preferences.area, blocked: preferences.blocked, style: preferences.style,
          cloudRevision: cloud.revision, scale: displayScale, active: isActive)
      ) {
        await model.prepare(
          .init(
            items: player.bullets, style: preferences.style, keywords: preferences.blocked,
            size: proxy.size, area: preferences.area, point: point, scale: displayScale,
            injectsInspector: isActive))
      }
    }
    .onAppear { model.attach(player) }
    .onDisappear {
      if isActive { model.releaseInspector() }
      model.detach()
    }
    .onReceive(jumpPublisher) { note in
      guard let item = note.object as AnyObject?, item === player.engine.playbackItem else { return }
      // seek 后冻结中的弹幕样本会错位，必须清掉内核的 pauseClock。
      player.bulletInspector.clearTimeline()
    }
  }

  private var jumpPublisher: NotificationCenter.Publisher {
    NotificationCenter.default.publisher(
      for: player.engine.engineKind == .mpv
        ? .piliEngineTimeJumped : AVPlayerItem.timeJumpedNotification)
  }
}

/// 内核渲染面的 SwiftUI 包装。`fps` 传屏幕上限（ProMotion 上为 120），不能传 0。
private struct DanmakuSurfaceView: UIViewRepresentable {
  let scene: BulletScene?
  let engine: (any PlaybackEngine)?
  let inspector: BulletInspector?
  let fps: Int

  func makeUIView(context: Context) -> BulletLayer.Surface {
    BulletLayer.Surface()
  }

  func updateUIView(_ view: BulletLayer.Surface, context: Context) {
    view.configure(scene, engine, inspector, fps)
  }

  static func dismantleUIView(_ view: BulletLayer.Surface, coordinator: ()) {
    view.close()
  }
}

/// 点选面：命中测试自己决定是否拦截触摸。
private struct DanmakuTapSurfaceView: UIViewRepresentable {
  let inspector: BulletInspector
  let isActive: Bool

  func makeCoordinator() -> Coordinator { Coordinator(inspector: inspector) }

  func makeUIView(context: Context) -> DanmakuTapView {
    let view = DanmakuTapView()
    view.backgroundColor = .clear
    view.inspector = inspector
    view.isActive = isActive
    view.addGestureRecognizer(
      UITapGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.tap(_:))))
    return view
  }

  func updateUIView(_ view: DanmakuTapView, context: Context) {
    view.inspector = inspector
    view.isActive = isActive
    view.isUserInteractionEnabled = isActive
    context.coordinator.inspector = inspector
  }

  @MainActor
  final class Coordinator: NSObject {
    var inspector: BulletInspector

    init(inspector: BulletInspector) {
      self.inspector = inspector
    }

    @objc func tap(_ recognizer: UITapGestureRecognizer) {
      guard let view = recognizer.view else { return }
      inspector.select(recognizer.location(in: view))
      // 点在空白处：收起已有详情，把这一次点击当成「取消选中」。
      if inspector.pick == nil { inspector.clearTimeline() }
    }
  }
}

private final class DanmakuTapView: UIView {
  var inspector: BulletInspector?
  var isActive = true

  override func hitTest(_ point: CGPoint, with event: UIEvent?) -> UIView? {
    guard isActive, !isHidden, alpha > 0.01, isUserInteractionEnabled else { return nil }
    // 有选中弹幕时整面接收点击，任何位置都是「点空白收起」。
    if inspector?.pick != nil { return self }
    return inspector?.locate?(point) != nil ? self : nil
  }
}

/// 点中弹幕的轻量详情：内容、时间、点赞与举报入口先只展示。
private struct DanmakuPickCard: View {
  let pick: BulletPick
  let onClose: () -> Void

  var body: some View {
    VStack(alignment: .leading, spacing: Spacing.s) {
      HStack(alignment: .top, spacing: Spacing.s) {
        Text(pick.text)
          .font(.subheadline.weight(.medium))
          .lineLimit(3)
          .frame(maxWidth: .infinity, alignment: .leading)
        Button(action: onClose) {
          Image(systemName: "xmark")
            .font(.footnote.weight(.semibold))
            .frame(width: Sizing.minTapTarget, height: Sizing.minTapTarget)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("关闭")
      }
      HStack(spacing: Spacing.l) {
        Label(DurationFormatter.string(from: pick.bullet.time), systemImage: "clock")
        Label(likes, systemImage: "hand.thumbsup")
        Label("举报", systemImage: "flag")
      }
      .font(.caption)
      .foregroundStyle(.secondary)
      .labelStyle(.titleAndIcon)
    }
    .padding(.leading, Spacing.l)
    .padding(.vertical, Spacing.xs)
    .padding(.trailing, Spacing.xs)
    .background(.ultraThinMaterial, in: .rect(cornerRadius: CornerRadius.card))
    .environment(\.colorScheme, .dark)
    .accessibilityElement(children: .combine)
    .accessibilityAction(named: Text("关闭")) { onClose() }
  }

  private var likes: String {
    let count = max(0, pick.bullet.likes ?? 0)
    return count > 0 ? count.formatted() : "点赞"
  }
}

#Preview("弹幕叠加层（mock）") {
  DanmakuMockOverlay()
    .frame(width: 640, height: 360)
    .padding()
}

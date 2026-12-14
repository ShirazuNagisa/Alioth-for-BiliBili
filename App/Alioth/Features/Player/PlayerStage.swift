import AliothDesignSystem
import SwiftUI

/// 播放舞台：承载面 + 手势层 + 控制层 + 状态浮层。
/// 内联与全屏共用同一份，靠 `isFullscreen` 决定控制层的差异。
struct PlayerStage: View {
  @Bindable var model: VideoPlayerViewModel
  let title: String
  let isFullscreen: Bool
  let onToggleFullscreen: () -> Void

  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver

  var body: some View {
    ZStack {
      // 全屏时画面与手势层铺满整块屏幕（不受刘海 / Home 指示条限制），控制层留在安全区内；
      // 内联时**必须**留在 16:9 容器里，否则 mpv 的绘制层会跟着忽略安全区、
      // 从状态栏底下长出来（实测会顶到状态栏、把封面挤出容器）。
      let edges: Edge.Set = isFullscreen ? .all : []
      Color.black.ignoresSafeArea(.all, edges: edges)
      PlayerSurfaceView(service: model.service)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .ignoresSafeArea(.all, edges: edges)

      PlayerGestureCatcher(
        onTap: { count, point, size in
          model.handleTap(count: count, x: Double(point.x), width: Double(size.width))
        },
        onSlideBegan: { axis, translation, _, size in
          model.beginSlide(
            axis: axis, dy: Double(translation.y), height: Double(size.height))
        },
        onSlideChanged: { axis, translation, _, size in
          model.updateSlide(
            axis: axis,
            dx: Double(translation.x), dy: Double(translation.y),
            width: Double(size.width), height: Double(size.height))
        },
        onSlideEnded: { axis, point, size, cancelled in
          // 内核的取消区域：松开手指，取消进退。
          let cancels = axis == .seek && model.cancelsSeek(at: point, size: size)
          model.endSlide(axis: axis, cancelled: cancelled || cancels)
        },
        onLongPress: { model.setBoosting($0) }
      )
      .ignoresSafeArea(.all, edges: edges)

      // 弹幕叠加层：在视频之上、控制层之下。全屏宿主盖住内联宿主时只有前台那份占用 inspector。
      if model.danmakuEnabled, let danmaku = model.danmakuModel {
        DanmakuOverlayView(
          player: danmaku,
          preferences: model.danmakuPreferences,
          isFullscreen: isFullscreen,
          isActive: isFullscreen || !model.isFullscreen
        )
        .ignoresSafeArea(.all, edges: edges)
      }

      if model.showsControls {
        PlayerControlsView(
          model: model,
          title: title,
          isFullscreen: isFullscreen,
          onToggleFullscreen: onToggleFullscreen
        )
        .transition(.opacity)
      }

      PlayerStatusOverlay(model: model)
      PlayerHUDOverlay(model: model)
    }
    .animation(reduceMotion ? nil : Motion.quick, value: model.showsControls)
    .background(Color.black)
    .accessibilityElement(children: .contain)
    .accessibilityAction(named: Text("播放或暂停")) { model.togglePlay() }
    .accessibilityAction(named: Text("后退 10 秒")) { model.skip(by: -10) }
    .accessibilityAction(named: Text("前进 10 秒")) { model.skip(by: 10) }
    .sheet(isPresented: danmakuSettingsPresented) {
      DanmakuSettingsView(preferences: model.danmakuPreferences)
    }
    .sheet(isPresented: danmakuComposerPresented) {
      DanmakuComposerSheet(time: model.displayedTime, send: model.sendDanmaku)
    }
    .onAppear { model.setAutoHideSuppressed(voiceOver) }
    .onChange(of: voiceOver) { _, next in model.setAutoHideSuppressed(next) }
    .onChange(of: model.state.isPlaying) { _, playing in model.handlePlayingChange(playing) }
  }

  /// 内联与全屏两个舞台共享同一份呈现状态，只让当前前台的那一个弹 sheet。
  private var danmakuSettingsPresented: Binding<Bool> {
    Binding(
      get: { model.showsDanmakuSettings && isFullscreen == model.isFullscreen },
      set: { model.showsDanmakuSettings = $0 })
  }

  private var danmakuComposerPresented: Binding<Bool> {
    Binding(
      get: { model.showsDanmakuComposer && isFullscreen == model.isFullscreen },
      set: { model.showsDanmakuComposer = $0 })
  }

}

/// 手势 HUD。手势期间 60–120 Hz 更新，只让这个叶子重算。
private struct PlayerHUDOverlay: View {
  @Bindable var model: VideoPlayerViewModel

  var body: some View {
    if model.isBoosting {
      hudView(PlayerHUD(kind: .seek, value: 0, total: 0), overrideText: "2× 快进中")
        .accessibilityHidden(true)
    } else if let hud = model.hud {
      hudView(hud, overrideText: nil)
    }
  }

  private func hudView(_ hud: PlayerHUD, overrideText: String?) -> some View {
    HStack(spacing: Spacing.s) {
      Image(systemName: hud.systemImage)
      Text(overrideText ?? hud.text)
        .font(.subheadline.monospacedDigit())
    }
    .foregroundStyle(.white)
    .padding(.horizontal, Spacing.l)
    .padding(.vertical, Spacing.m)
    .glassEffect(.regular, in: .capsule)
    .transition(.opacity)
    .accessibilityElement(children: .combine)
    .accessibilityLabel(Text(overrideText ?? hud.text))
  }
}

/// 播放错误/缓冲状态。独立成叶子视图，避免 4 Hz 的状态更新让整个 PlayerStage 重算。
private struct PlayerStatusOverlay: View {
  @Bindable var model: VideoPlayerViewModel

  var body: some View {
    if let message = model.state.errorMessage {
      VStack(spacing: Spacing.m) {
        Image(systemName: "exclamationmark.triangle")
          .font(.title2)
        Text(message)
          .font(.footnote)
          .multilineTextAlignment(.center)
        Button("重试") { Task { await model.reload() } }
          .buttonStyle(.borderedProminent)
          .frame(minHeight: Sizing.minTapTarget)
      }
      .foregroundStyle(.white)
      .padding(Spacing.l)
      .frame(maxWidth: .infinity, maxHeight: .infinity)
      .background(.black.opacity(0.72))
      .accessibilityElement(children: .contain)
    } else if model.isBuffering {
      ProgressView()
        .controlSize(.large)
        .tint(.white)
        .accessibilityLabel("正在加载")
    }
  }
}

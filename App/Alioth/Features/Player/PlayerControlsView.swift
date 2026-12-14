import AliothDesignSystem
import SwiftUI

/// 播放器控制层。视觉对标系统播放器：顶部标题、中间传输键、底部进度条 + 右侧动作。
struct PlayerControlsView: View {
  @Bindable var model: VideoPlayerViewModel
  let title: String
  let isFullscreen: Bool
  let onToggleFullscreen: () -> Void

  var body: some View {
    ZStack {
      // 系统播放器同款压暗层：亮画面上的白色标题/时间必须可读。
      // 只是控制层的背景，不是内容层玻璃，不参与 Reduce Transparency。
      scrim
      VStack(spacing: 0) {
        topBar
        Spacer(minLength: 0)
        transportRow
        Spacer(minLength: 0)
        bottomBar
      }
      .padding(.horizontal, Spacing.l)
      .padding(.vertical, Spacing.m)
    }
    .foregroundStyle(.white)
    // 控制层是视频上的浮层，不跟随无障碍字号继续放大：
    // 无障碍大字号会把「画质」标签挤成「108…」，而且系统播放器本身也不随 Dynamic Type 放大。
    .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
    .sensoryFeedback(.selection, trigger: model.state.isPlaying)
    .sensoryFeedback(.selection, trigger: model.danmakuEnabled)
    .sensoryFeedback(.impact(weight: .light), trigger: model.state.quality?.id)
  }

  private var scrim: some View {
    VStack(spacing: 0) {
      LinearGradient(
        colors: [.black.opacity(0.6), .black.opacity(0.0)],
        startPoint: .top, endPoint: .bottom
      )
      .frame(height: 96)
      Spacer(minLength: 0)
      LinearGradient(
        colors: [.black.opacity(0.0), .black.opacity(0.7)],
        startPoint: .top, endPoint: .bottom
      )
      .frame(height: 140)
    }
    .allowsHitTesting(false)
    .accessibilityHidden(true)
  }

  // MARK: - 顶部

  private var topBar: some View {
    HStack(spacing: Spacing.s) {
      if isFullscreen {
        PlayerIconButton(systemImage: "xmark", label: "关闭全屏") {
          model.exitFullscreen()
        }
      }
      Text(title)
        .font(.subheadline.weight(.semibold))
        .lineLimit(1)
        .accessibilityAddTraits(.isHeader)
      Spacer(minLength: Spacing.s)
    }
  }

  // MARK: - 中间

  private var transportRow: some View {
    HStack(spacing: Spacing.xl) {
      PlayerIconButton(systemImage: "gobackward.10", label: "后退 10 秒") {
        model.skip(by: -10)
      }
      PlayerIconButton(
        systemImage: model.state.isPlaying ? "pause.fill" : "play.fill",
        label: model.state.isPlaying ? "暂停" : "播放",
        isProminent: true
      ) {
        model.togglePlay()
      }
      PlayerIconButton(systemImage: "goforward.10", label: "前进 10 秒") {
        model.skip(by: 10)
      }
    }
  }

  // MARK: - 底部

  private var bottomBar: some View {
    VStack(spacing: Spacing.xs) {
      HStack(spacing: Spacing.s) {
        Text(DurationFormatter.string(from: model.displayedTime))
          .font(.caption.monospacedDigit())
          .accessibilityHidden(true)
        Slider(
          value: Binding(
            get: { min(max(model.displayedTime, 0), max(model.state.duration, 1)) },
            set: { model.scrubbing = $0 }
          ),
          in: 0...max(model.state.duration, 1)
        ) { editing in
          if !editing, let target = model.scrubbing {
            model.seek(to: target)
            model.scrubbing = nil
          }
        }
        .tint(.white)
        .accessibilityLabel("播放进度")
        .accessibilityValue(DurationFormatter.string(from: model.displayedTime))
        Text(DurationFormatter.string(from: model.state.duration))
          .font(.caption.monospacedDigit())
          .accessibilityHidden(true)
      }

      HStack(spacing: Spacing.xs) {
        qualityMenu
        rateMenu
        danmakuMenu
        Spacer(minLength: Spacing.s)
        if model.service.isPictureInPictureAvailable {
          PlayerIconButton(systemImage: "pip.enter", label: "画中画") {
            model.service.setPictureInPicture(true)
          }
        }
        AirPlayRoutePicker(
          prioritizesVideoDevices: model.service.supportsExternalVideoPlayback
        )
        .frame(width: Sizing.minTapTarget, height: Sizing.minTapTarget)
        .accessibilityLabel("隔空播放")
        PlayerIconButton(
          systemImage: isFullscreen
            ? "arrow.down.right.and.arrow.up.left" : "arrow.up.left.and.arrow.down.right",
          label: isFullscreen ? "退出全屏" : "进入全屏"
        ) {
          onToggleFullscreen()
        }
      }
    }
  }

  // MARK: - 菜单

  private var qualityMenu: some View {
    Menu {
      if model.state.availableQualities.isEmpty {
        Text("暂无可选画质")
      } else {
        ForEach(model.state.availableQualities) { quality in
          Button {
            Task { await model.selectQuality(quality) }
          } label: {
            if quality.id == model.state.quality?.id {
              Label(quality.label, systemImage: "checkmark")
            } else {
              Text(quality.label)
            }
          }
        }
      }
    } label: {
      menuLabel(systemImage: "slider.horizontal.3", text: model.state.quality?.label)
    }
    .menuStyle(.borderlessButton)
    .accessibilityLabel("画质")
    .disabled(model.state.availableQualities.isEmpty || model.state.isSwitching)
  }

  private var rateMenu: some View {
    Menu {
      ForEach(SpeedPresets.current(UserDefaults.standard), id: \.self) { speed in
        Button {
          model.setRate(speed)
        } label: {
          if abs(speed - model.state.rate) < 0.01 {
            Label(rateText(speed), systemImage: "checkmark")
          } else {
            Text(rateText(speed))
          }
        }
      }
    } label: {
      menuLabel(systemImage: "speedometer", text: rateText(model.state.rate))
    }
    .menuStyle(.borderlessButton)
    .accessibilityLabel("播放速度")
  }

  private var danmakuMenu: some View {
    Menu {
      Toggle("弹幕开关", isOn: $model.danmakuEnabled)
      Button {
        model.presentDanmakuComposer()
      } label: {
        Label("发弹幕", systemImage: "paperplane")
      }
      .disabled(model.danmakuModel == nil)
      Button {
        model.presentDanmakuSettings()
      } label: {
        Label("弹幕设置", systemImage: "gearshape")
      }
    } label: {
      menuLabel(
        systemImage: model.danmakuEnabled ? "text.bubble.fill" : "text.bubble",
        text: nil)
    }
    .menuStyle(.borderlessButton)
    .accessibilityLabel("弹幕")
  }

  private func rateText(_ rate: Double) -> String {
    rate.formatted(.number.precision(.fractionLength(rate == rate.rounded() ? 0 : 2))) + "×"
  }

  private func menuLabel(systemImage: String, text: String?) -> some View {
    HStack(spacing: Spacing.xxs) {
      Image(systemName: systemImage)
        .font(.body.weight(.semibold))
      if let text {
        Text(text)
          .font(.caption.weight(.semibold))
          .lineLimit(1)
      }
    }
    .frame(minWidth: Sizing.minTapTarget, minHeight: Sizing.minTapTarget)
    .padding(.horizontal, Spacing.xs)
    .contentShape(.rect)
  }
}

/// 控制层里的图标按钮：可点区域不小于 44pt，带 VoiceOver 标签。
private struct PlayerIconButton: View {
  let systemImage: String
  let label: String
  var isProminent = false
  let action: () -> Void

  var body: some View {
    Button(action: action) {
      Image(systemName: systemImage)
        .font(isProminent ? .largeTitle.weight(.semibold) : .body.weight(.semibold))
        .frame(
          width: isProminent ? Sizing.avatarLarge + Spacing.m : Sizing.minTapTarget,
          height: isProminent ? Sizing.avatarLarge + Spacing.m : Sizing.minTapTarget
        )
        // 亮画面上白色传输键会失去对比；给一个轻量深色圆形衬底（不是内容玻璃）。
        .background(.black.opacity(isProminent ? 0.35 : 0.28), in: .circle)
        .contentShape(.rect)
    }
    .buttonStyle(.plain)
    .foregroundStyle(.white)
    .accessibilityLabel(Text(label))
  }
}

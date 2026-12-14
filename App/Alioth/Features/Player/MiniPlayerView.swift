import AliothDesignSystem
import SwiftUI

/// 标签栏上方的播放中组件（iOS 26 `tabViewBottomAccessory` 的内容）。
///
/// 左侧是**同一个 mpv 绘制面**缩到 16:9 的小窗，不是封面截图；退出详情页后画面继续，
/// 点击信息区回详情页，播放/暂停与关闭是独立按钮。
struct MiniPlayerView: View {
  let session: PlaybackSession
  let onOpen: () -> Void
  /// 详情展开时 mini player 仍挂在标签栏上（用于测量 frame / 承接画面），但视觉上隐藏。
  var isHidden = false

  @Environment(\.accessibilityReduceMotion) private var reduceMotion

  var body: some View {
    HStack(spacing: Spacing.s) {
      infoButton
      playButton
      closeButton
    }
    // 底部附件槽高度由系统约束，无法容纳 AX 全档字号；保留标题的可读性上限，
    // 完整标题仍通过 VoiceOver label 播报。
    .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
    .padding(.horizontal, Spacing.m)
    .frame(height: 56)
    .overlay(alignment: .topLeading) {
      if !isHidden { progressLine }
    }
    .opacity(isHidden ? 0 : 1)
    .allowsHitTesting(!isHidden)
    .accessibilityHidden(isHidden)
  }

  // MARK: - 信息区

  private var infoButton: some View {
    Button(action: onOpen) {
      HStack(spacing: Spacing.m) {
        video
        VStack(alignment: .leading, spacing: 1) {
          Text(verbatim: session.mediaTitle)
            .font(.subheadline.weight(.semibold))
            .lineLimit(1)
          if let author = session.mediaAuthor, !author.isEmpty {
            Text(verbatim: author)
              .font(.caption)
              .foregroundStyle(.secondary)
              .lineLimit(1)
          }
        }
        Spacer(minLength: 0)
      }
      .contentShape(Rectangle())
    }
    .buttonStyle(.plain)
    .accessibilityLabel(Text("正在播放：\(session.mediaTitle)"))
    .accessibilityHint(Text("打开视频详情"))
  }

  /// 实时画面：和详情页、全屏共用 `PlaybackService` 的 slot，内核负责 drawable 交接。
  /// 同时把画面在全局坐标里的 frame 记给会话，作为展开动画的起点。
  private var video: some View {
    PlayerSurfaceView(service: session.service)
      .frame(width: 56, height: 32)
      .background(Color.black)
      .clipShape(.rect(cornerRadius: 6, style: .continuous))
      .background(
        GeometryReader { proxy in
          Color.clear
            .onAppear { session.setMiniVideoFrame(proxy.frame(in: .global)) }
            .onChange(of: proxy.frame(in: .global)) { _, next in
              session.setMiniVideoFrame(next)
            }
        }
      )
      .accessibilityHidden(true)
  }

  // MARK: - 控制

  private var playButton: some View {
    Button {
      if session.hasEnded {
        session.replay()
      } else {
        session.togglePlay()
      }
    } label: {
      Image(systemName: playSymbol)
        .font(.body.weight(.semibold))
        .frame(width: Sizing.minTapTarget, height: Sizing.minTapTarget)
        .contentShape(Rectangle())
    }
    .buttonStyle(.plain)
    .accessibilityLabel(Text(playLabel))
  }

  private var closeButton: some View {
    Button {
      session.stop()
    } label: {
      Image(systemName: "xmark")
        .font(.body.weight(.semibold))
        .foregroundStyle(.secondary)
        .frame(width: Sizing.minTapTarget, height: Sizing.minTapTarget)
        .contentShape(Rectangle())
    }
    .buttonStyle(.plain)
    .accessibilityLabel(Text("关闭播放"))
  }

  private var playSymbol: String {
    if session.hasEnded { return "arrow.counterclockwise" }
    return session.state.isPlaying ? "pause.fill" : "play.fill"
  }

  private var playLabel: String {
    if session.hasEnded { return String(localized: "重新播放") }
    return session.state.isPlaying ? String(localized: "暂停") : String(localized: "播放")
  }

  // MARK: - 进度

  private var progressLine: some View {
    // 用合成层缩放而不是逐帧改宽度，避免播放期间持续触发布局。
    Rectangle()
      .fill(Color.accentColor)
      .frame(height: 1.5)
      .scaleEffect(x: session.progress, y: 1, anchor: .leading)
      .allowsHitTesting(false)
      .animation(reduceMotion ? nil : .linear(duration: 0.25), value: session.progress)
  }
}

#Preview("mini player") {
  let session = PlaybackSession(service: PreviewPlaybackService())
  return MiniPlayerView(session: session, onOpen: {})
    .task { await session.load(.playerPreview, from: .home) }
    .padding()
}

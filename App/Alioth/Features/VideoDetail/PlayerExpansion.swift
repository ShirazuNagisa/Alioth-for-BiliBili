import SwiftUI

/// 从 mini player 展开到详情页时，播放器区域的形变参数。
///
/// `startFrame` 是 mini player 实时画面在全局坐标里的 frame；
/// 播放器在自己的最终布局位置按 `progress` 从 startFrame 插值过来，
/// 内容区同时按 progress 淡入。收起时反向。
struct PlayerExpansionState: Equatable {
  var progress: CGFloat
  var startFrame: CGRect
  /// 播放器在详情页里的最终 frame（全局坐标）。
  var endFrame: CGRect
}

private struct PlayerExpansionKey: EnvironmentKey {
  static var defaultValue: PlayerExpansionState? { nil }
}

extension EnvironmentValues {
  var playerExpansion: PlayerExpansionState? {
    get { self[PlayerExpansionKey.self] }
    set { self[PlayerExpansionKey.self] = newValue }
  }
}

/// 把播放器从 mini 的 frame 形变到自己的最终 frame。
///
/// 只改视觉变换，不改布局：内容区的位置保持最终状态，避免展开过程中文字跳动。
struct PlayerExpansionModifier: ViewModifier {
  let expansion: PlayerExpansionState?

  @ViewBuilder func body(content: Content) -> some View {
    if let expansion, expansion.endFrame.width > 0, expansion.endFrame.height > 0,
      expansion.startFrame.width > 0, expansion.startFrame.height > 0
    {
      let p = min(max(expansion.progress, 0), 1)
      let start = expansion.startFrame
      let final = expansion.endFrame
      let current = CGRect(
        x: start.minX + (final.minX - start.minX) * p,
        y: start.minY + (final.minY - start.minY) * p,
        width: start.width + (final.width - start.width) * p,
        height: start.height + (final.height - start.height) * p
      )
      let scale = current.width / final.width
      let dx = current.midX - final.midX
      let dy = current.midY - final.midY

      content
        .scaleEffect(scale, anchor: .center)
        .offset(x: dx, y: dy)
        .accessibilityHidden(p < 0.6)
    } else {
      content
    }
  }
}

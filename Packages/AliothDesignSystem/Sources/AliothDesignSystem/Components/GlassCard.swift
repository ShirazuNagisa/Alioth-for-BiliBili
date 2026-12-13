import SwiftUI

/// 自定义浮动控件的玻璃容器。
///
/// **只用于自定义浮动控件**（悬浮工具条、迷你播放器、浮动操作按钮）。
/// 内容层一律不用玻璃；导航栏 / 工具栏 / Tab 栏交给系统默认外观。
///
/// 内部用 `GlassEffectContainer` 把同一组玻璃元素合成一体，
/// 展开 / 合并时系统自己处理融合与形变；Reduce Transparency 打开时
/// 系统会自动退回到不透明材质，这里不需要额外分支。
public struct GlassCard<Content: View>: View {
  private let spacing: CGFloat
  private let padding: CGFloat
  private let content: Content

  /// - Parameters:
  ///   - spacing: `GlassEffectContainer` 的融合间距。
  ///   - padding: 内容到玻璃边缘的内边距。
  public init(
    spacing: CGFloat = Spacing.m,
    padding: CGFloat = Spacing.l,
    @ViewBuilder content: () -> Content
  ) {
    self.spacing = spacing
    self.padding = padding
    self.content = content()
  }

  public var body: some View {
    GlassEffectContainer(spacing: spacing) {
      content
        .padding(padding)
        .glassEffect(
          .regular,
          in: ConcentricRectangle(corners: .concentric(minimum: .fixed(CornerRadius.floating)))
        )
    }
  }
}

/// 玻璃质感的浮动按钮（胶囊）。
///
/// 同样只用于浮动控件层；可点区域不小于 44pt。
public struct GlassActionButton: View {
  private let title: String
  private let systemImage: String?
  private let action: () -> Void

  public init(title: String, systemImage: String? = nil, action: @escaping () -> Void) {
    self.title = title
    self.systemImage = systemImage
    self.action = action
  }

  public var body: some View {
    Button(action: action) {
      HStack(spacing: Spacing.s) {
        if let systemImage {
          Image(systemName: systemImage)
        }
        Text(verbatim: title)
          .font(.subheadline)
      }
      .padding(.horizontal, Spacing.l)
      .frame(minHeight: Sizing.minTapTarget)
      .contentShape(Capsule())
    }
    .buttonStyle(.plain)
    .foregroundStyle(Color.primary)
    .glassEffect(.regular.interactive(), in: Capsule())
    .accessibilityLabel(Text(verbatim: title))
  }
}

#Preview("Glass") {
  ZStack(alignment: .bottom) {
    LinearGradient(
      colors: [Color.accentColor.opacity(0.35), Color.secondary.opacity(0.2)],
      startPoint: .topLeading,
      endPoint: .bottomTrailing
    )
    .ignoresSafeArea()

    GlassCard {
      HStack(spacing: Spacing.l) {
        Image(systemName: "play.fill")
          .font(.title)
        VStack(alignment: .leading, spacing: Spacing.xxs) {
          Text(verbatim: "Floating Control")
            .font(.subheadline)
          Text(verbatim: "0:42 / 3:15")
            .font(.caption)
            .monospacedDigit()
            .foregroundStyle(Color.secondary)
        }
      }
    }
    .padding(Spacing.l)
  }
  .overlay(alignment: .topTrailing) {
    GlassActionButton(title: "Play", systemImage: "play.fill") {}
      .padding(Spacing.l)
  }
}

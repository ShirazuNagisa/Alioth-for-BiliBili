import SwiftUI

/// 胶囊小标签（「直播中」「已关注」等）。
///
/// 文案由调用方传入；颜色只用语义色与 `Color.accentColor`，不在包里定品牌色。
public struct Badge: View {
  public enum Style: Sendable, Hashable {
    /// 次要信息：次级文字 + 极淡底。
    case neutral
    /// 需要强调：强调色文字 + 强调色淡底。
    case accent
  }

  private let title: String
  private let systemImage: String?
  private let style: Style

  public init(_ title: String, systemImage: String? = nil, style: Style = .neutral) {
    self.title = title
    self.systemImage = systemImage
    self.style = style
  }

  private var foreground: Color {
    style == .accent ? Color.accentColor : Color.secondary
  }

  private var background: Color {
    style == .accent ? Color.accentColor.opacity(0.15) : Color.secondary.opacity(0.12)
  }

  public var body: some View {
    HStack(spacing: Spacing.xs) {
      if let systemImage {
        Image(systemName: systemImage)
      }
      Text(verbatim: title)
    }
    .font(.caption)
    .foregroundStyle(foreground)
    .padding(.horizontal, Spacing.s)
    .padding(.vertical, Spacing.xs)
    .background(background, in: Capsule())
    .accessibilityElement(children: .combine)
    .accessibilityLabel(Text(verbatim: title))
  }
}

#Preview("Badge") {
  HStack(spacing: Spacing.m) {
    Badge("LIVE", systemImage: "dot.radiowaves.left.and.right", style: .accent)
    Badge("1080P", style: .neutral)
    Badge("Following", systemImage: "checkmark")
  }
  .padding(Spacing.l)
}

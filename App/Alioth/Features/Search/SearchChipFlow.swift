import AliothDesignSystem
import SwiftUI

/// 标签流布局：搜索历史 / 推荐词按可用宽度自动换行。
///
/// 只负责排布，不参与内容；空态里用它替代网格，长关键词不会被截成等宽格子。
struct SearchChipFlow: Layout {
  var spacing: CGFloat = Spacing.s

  func sizeThatFits(
    proposal: ProposedViewSize, subviews: Subviews, cache: inout ()
  ) -> CGSize {
    let limit = proposal.width.flatMap { $0 > 0 ? $0 : nil } ?? .infinity
    var lineWidth: CGFloat = 0
    var lineHeight: CGFloat = 0
    var totalWidth: CGFloat = 0
    var totalHeight: CGFloat = 0

    for subview in subviews {
      let size = subview.sizeThatFits(.unspecified)
      let advance = lineWidth > 0 ? spacing + size.width : size.width
      if lineWidth > 0, lineWidth + advance > limit {
        totalWidth = max(totalWidth, lineWidth)
        totalHeight += lineHeight + spacing
        lineWidth = size.width
        lineHeight = size.height
      } else {
        lineWidth += advance
        lineHeight = max(lineHeight, size.height)
      }
    }

    totalWidth = max(totalWidth, lineWidth)
    totalHeight += lineHeight
    return CGSize(width: totalWidth, height: totalHeight)
  }

  func placeSubviews(
    in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()
  ) {
    var x = bounds.minX
    var y = bounds.minY
    var lineHeight: CGFloat = 0

    for subview in subviews {
      let size = subview.sizeThatFits(.unspecified)
      if x > bounds.minX, x + size.width > bounds.maxX {
        x = bounds.minX
        y += lineHeight + spacing
        lineHeight = 0
      }
      subview.place(
        at: CGPoint(x: x, y: y), anchor: .topLeading,
        proposal: ProposedViewSize(size))
      x += size.width + spacing
      lineHeight = max(lineHeight, size.height)
    }
  }
}

/// 搜索空态里的胶囊按钮（默认词 / 历史 / 域切换共用）。
///
/// 文案由调用方给；选中态只用强调色，不在包里定品牌色。
struct SearchChip: View {
  let title: String
  var systemImage: String? = nil
  var isSelected = false
  let action: () -> Void

  @Environment(\.accessibilityDifferentiateWithoutColor) private var differentiate
  @Environment(\.colorSchemeContrast) private var contrast

  var body: some View {
    Button(action: action) {
      HStack(spacing: Spacing.xs) {
        if let systemImage {
          Image(systemName: systemImage)
            .font(.caption)
        }
        Text(verbatim: title)
          .font(.subheadline)
          .lineLimit(1)
      }
      .foregroundStyle(isSelected ? Color.accentColor : Color.primary)
      .padding(.horizontal, Spacing.m)
      .padding(.vertical, Spacing.s)
      .background(
        isSelected
          ? Color.accentColor.opacity(contrast == .increased ? 0.28 : 0.15)
          : Color.secondary.opacity(contrast == .increased ? 0.22 : 0.12),
        in: Capsule())
      .overlay {
        if isSelected, differentiate {
          Capsule().strokeBorder(Color.primary, lineWidth: 2)
        }
      }
      .contentShape(Capsule())
      .frame(minHeight: Sizing.minTapTarget)
    }
    .buttonStyle(.plain)
    .accessibilityLabel(Text(verbatim: title))
    .accessibilityAddTraits(isSelected ? .isSelected : [])
  }
}

#Preview("SearchChipFlow") {
  ScrollView {
    SearchChipFlow(spacing: Spacing.s) {
      SearchChip(title: "示例搜索词", systemImage: "sparkles") {}
      SearchChip(title: "一个更长的搜索历史关键词", systemImage: "clock") {}
      SearchChip(title: "番剧", isSelected: true) {}
      SearchChip(title: "直播回放") {}
    }
    .padding(Spacing.l)
  }
}

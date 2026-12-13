import SwiftUI

/// 分区标题行：标题 + 可选副标题 + 可选「更多」动作。
///
/// 文案全部由调用方给（本地化在 App 的 String Catalog）。
public struct SectionHeader: View {
  private let title: String
  private let subtitle: String?
  private let moreTitle: String?
  private let onMore: (() -> Void)?

  public init(
    title: String,
    subtitle: String? = nil,
    moreTitle: String? = nil,
    onMore: (() -> Void)? = nil
  ) {
    self.title = title
    self.subtitle = subtitle
    self.moreTitle = moreTitle
    self.onMore = onMore
  }

  public var body: some View {
    HStack(alignment: .firstTextBaseline, spacing: Spacing.s) {
      VStack(alignment: .leading, spacing: Spacing.xxs) {
        Text(verbatim: title)
          .font(.headline)
          .accessibilityAddTraits(.isHeader)
        if let subtitle {
          Text(verbatim: subtitle)
            .font(.footnote)
            .foregroundStyle(Color.secondary)
        }
      }
      Spacer(minLength: Spacing.s)
      if let moreTitle, let onMore {
        Button(action: onMore) {
          HStack(spacing: Spacing.xs) {
            Text(verbatim: moreTitle)
              .font(.subheadline)
            Image(systemName: "chevron.right")
              .font(.caption.weight(.semibold))
          }
          .frame(minHeight: Sizing.minTapTarget)
          .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .foregroundStyle(Color.accentColor)
        .accessibilityLabel(Text(verbatim: moreTitle))
      }
    }
  }
}

#Preview("SectionHeader") {
  VStack(alignment: .leading, spacing: Spacing.l) {
    SectionHeader(title: "Recommended")
    SectionHeader(title: "Popular", subtitle: "Updated hourly")
    SectionHeader(title: "Dynamics", moreTitle: "More") {}
  }
  .padding(Spacing.l)
}

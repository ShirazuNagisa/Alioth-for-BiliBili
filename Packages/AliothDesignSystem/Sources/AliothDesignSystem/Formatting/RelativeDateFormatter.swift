import Foundation
import SwiftUI

/// 相对时间格式化（「3 天前」）。
///
/// 走 `Date.AnchoredRelativeFormatStyle`，单位与措辞完全由系统 Locale 决定，
/// 包内不带任何语言相关字符串。
public enum RelativeDateFormatter {
  /// - Parameters:
  ///   - date: 被描述的时间点。
  ///   - reference: 参照时间，默认「现在」。
  ///   - presentation: `.numeric`（3 天前）/ `.named`（昨天）。
  public static func string(
    from date: Date,
    relativeTo reference: Date = .now,
    presentation: Date.RelativeFormatStyle.Presentation = .numeric,
    locale: Locale = .autoupdatingCurrent
  ) -> String {
    // `AnchoredRelativeFormatStyle` 描述的是「anchor 相对被格式化日期」，
    // 方向与直觉相反，所以把 date 当 anchor、reference 当被格式化值，
    // 得到「date 相对 reference」。
    Date.AnchoredRelativeFormatStyle(
      anchor: date,
      presentation: presentation,
      unitsStyle: .abbreviated,
      locale: locale
    )
    .format(reference)
  }

  /// nil 表示来源未提供发布时间。
  public static func string(
    from date: Date?,
    relativeTo reference: Date = .now,
    presentation: Date.RelativeFormatStyle.Presentation = .numeric,
    locale: Locale = .autoupdatingCurrent
  ) -> String? {
    date.map { string(from: $0, relativeTo: reference, presentation: presentation, locale: locale) }
  }
}

#Preview("RelativeDateFormatter") {
  let now = Date.now
  let offsets: [TimeInterval] = [-30, -300, -3_600, -3_600 * 30, -3_600 * 24 * 40]
  return VStack(alignment: .leading, spacing: Spacing.s) {
    ForEach(offsets, id: \.self) { offset in
      Text(verbatim: RelativeDateFormatter.string(from: now.addingTimeInterval(offset), relativeTo: now))
        .font(.subheadline)
    }
  }
  .padding(Spacing.l)
}

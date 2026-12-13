import Foundation
import SwiftUI

/// 时长格式化：一小时以内 `mm:ss`，超过一小时 `h:mm:ss`。
///
/// 走 `Duration.TimeFormatStyle`，分隔符与数字形状由系统 Locale 决定。
public enum DurationFormatter {
  /// - Parameters:
  ///   - seconds: 时长（秒）。小数部分向下取整，负值按 0 处理。
  public static func string(from seconds: TimeInterval, locale: Locale = .autoupdatingCurrent) -> String {
    let whole = max(0, Int(seconds.rounded(.down)))
    let pattern: Duration.TimeFormatStyle.Pattern =
      whole >= 3_600 ? .hourMinuteSecond : .minuteSecond(padMinuteToLength: 2)
    return Duration.seconds(whole).formatted(.time(pattern: pattern).locale(locale))
  }

  /// nil 表示时长未知，调用方据此不显示角标。
  public static func string(
    from seconds: TimeInterval?,
    locale: Locale = .autoupdatingCurrent
  ) -> String? {
    seconds.map { string(from: $0, locale: locale) }
  }
}

#Preview("DurationFormatter") {
  VStack(alignment: .leading, spacing: Spacing.s) {
    ForEach([0.0, 59.4, 75, 600, 3_599, 3_600, 3_725, 36_000], id: \.self) { value in
      Text(verbatim: DurationFormatter.string(from: value))
        .font(.subheadline)
        .monospacedDigit()
    }
  }
  .padding(Spacing.l)
}

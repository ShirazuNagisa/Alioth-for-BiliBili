import Foundation
import SwiftUI

/// 计数格式化（播放量 / 弹幕数等）。
///
/// 走 `FormatStyle` + `.notation(.compactName)`，由系统按当前 Locale 决定
/// 用「万 / 亿」还是「K / M」，包内不拼任何语言相关字符串。
public enum CountFormatter {
  /// - Parameters:
  ///   - count: 原始计数；负值按 0 处理。
  ///   - locale: 默认跟随系统。
  public static func string(from count: Int, locale: Locale = .autoupdatingCurrent) -> String {
    max(0, count).formatted(style(locale: locale))
  }

  /// nil 表示来源未提供该字段，调用方据此隐藏整段文案。
  public static func string(from count: Int?, locale: Locale = .autoupdatingCurrent) -> String? {
    count.map { string(from: $0, locale: locale) }
  }

  private static func style(locale: Locale) -> IntegerFormatStyle<Int> {
    IntegerFormatStyle<Int>(locale: locale)
      .notation(.compactName)
      .precision(.fractionLength(0...1))
  }
}

#Preview("CountFormatter") {
  VStack(alignment: .leading, spacing: Spacing.s) {
    ForEach([999, 1_234, 12_345, 123_456, 1_234_567, 123_456_789], id: \.self) { value in
      Text(verbatim: "\(value) → \(CountFormatter.string(from: value))")
        .font(.subheadline)
        .monospacedDigit()
    }
  }
  .padding(Spacing.l)
}

// Split from LiLite Sources/PiliNative/Library/MediaRow.swift lines 85-120: MediaStats formatting helpers only; MediaRow/PosterRow/RankedPersonRow views stay in the app layer.
import Foundation
/// Compact "1.2万播放 · 300弹幕" text used by several rows.
enum MediaStats {
  private static let monthDay = dateFormatter("MM-dd")
  private static let yearMonthDay = dateFormatter("yyyy-MM-dd")
  static func dateFormatter(_ format: String) -> DateFormatter {
    let formatter = DateFormatter()
    formatter.locale = Locale(identifier: "zh_CN")
    formatter.timeZone = .autoupdatingCurrent
    formatter.dateFormat = format
    return formatter
  }
  static func line(views: Int?, danmaku: Int? = nil, extra: [String?] = []) -> String {
    var parts: [String] = []
    if let views { parts.append(views.formatted(.number.notation(.compactName)) + "播放") }
    if let danmaku { parts.append(danmaku.formatted(.number.notation(.compactName)) + "弹幕") }
    parts += extra.compactMap { $0 }.filter { !$0.isEmpty }
    return parts.joined(separator: " · ")
  }
  /// "3小时前" within a day, "昨天", then "11-03" this year and "2024-11-03" before that.
  static func published(_ stamp: Int64?) -> String? {
    guard let stamp, stamp > 0 else { return nil }
    let date = Date(timeIntervalSince1970: TimeInterval(stamp))
    let now = Date()
    let seconds = now.timeIntervalSince(date)
    if seconds < 60 { return "刚刚" }
    if seconds < 3600 { return "\(Int(seconds / 60))分钟前" }
    if seconds < 86_400 { return "\(Int(seconds / 3600))小时前" }
    let cal = Calendar.current
    if cal.isDateInYesterday(date) { return "昨天" }
    let f = cal.isDate(date, equalTo: now, toGranularity: .year) ? monthDay : yearMonthDay
    return f.string(from: date)
  }
}


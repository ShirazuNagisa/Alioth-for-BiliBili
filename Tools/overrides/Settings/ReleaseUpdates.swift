// Split from LiLite Sources/PiliNative/Settings/ReleaseUpdates.swift (update UI stays upstream; Alioth will get its own release channel).
import Foundation
struct UpstreamRelease: Codable, Identifiable {
  let tag_name: String, created_at: Date, body: String?, draft: Bool?, prerelease: Bool?
  var id: String { tag_name }
  /// This app's own repository (轻哩 LiLite): source, releases and issue reports.
  static let lilite = URL(string: "https://github.com/liuliuya2333/LiLite")!
  static let project = lilite
  /// The installed version; a release tagged above it is offered as an update.
  static let pinned = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0"
  static let pinnedDate = Date(timeIntervalSince1970: 1793691286)
  var page: URL { Self.project.appendingPathComponent("releases/tag").appendingPathComponent(tag_name) }
  var newer: Bool {
    guard tag_name != Self.pinned else { return false }
    func parts(_ s: String) -> [Int]? {
      let number = s.hasPrefix("v") ? String(s.dropFirst()) : s
      let fields = number.components(separatedBy: ".")
      guard fields.count <= 6, fields.allSatisfy({ !$0.isEmpty && $0.utf8.allSatisfy { (48...57).contains($0) } && Int($0) != nil }) else { return nil }
      return fields.compactMap(Int.init)
    }
    if let l = parts(tag_name), let r = parts(Self.pinned) {
      for index in 0..<max(l.count, r.count) {
        let a = l.indices.contains(index) ? l[index] : 0, b = r.indices.contains(index) ? r[index] : 0
        if a != b { return a > b }
      }
      return false
    }
    return created_at > Self.pinnedDate
  }
}

// Split from LiLite Sources/PiliNative/Settings/SpeedSettings.swift (view stays upstream).
import Foundation
enum SpeedPresets {
  static let key = "player.speedList"
  static let defaults: [Double] = [0.5, 0.75, 1, 1.25, 1.5, 1.75, 2, 3]
  static func valid(_ n: Double) -> Bool { Float(n).isFinite && Float(n) > 0 }
  static func checked(_ v: [Double]) -> Bool {
    !v.isEmpty && v.contains(1) && v.allSatisfy(valid) && Set(v.map(Float.init)).count == v.count
  }
  static func decode(_ data: Data) -> [Double] {
    guard let v = try? JSONDecoder().decode([Double].self, from: data), checked(v) else {
      return defaults
    }
    return v.sorted()
  }
  static func current(_ d: UserDefaults) -> [Double] { decode(d.data(forKey: key) ?? Data()) }
}

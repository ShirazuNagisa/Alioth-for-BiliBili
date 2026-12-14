import Foundation
import Observation

/// 弹幕设置：读写内核沿用的 `dm.*` / `video.danmaku.enabled` 键，并作为界面层的唯一可观察入口。
///
/// 写入即持久化：每个属性都直接落到 `UserDefaults`，因此播放器、设置页与发送页共享同一份值，
/// 不需要额外的保存按钮。`DanmakuStyle` 整条 JSON 仍由内核 `save(_:)` 校验后写入 `dm.layout.v1`。
@MainActor
@Observable
final class DanmakuPreferences {
  /// 全局共享：播放器与设置页读写同一份值，改完立即影响正在播放的叠加层。
  static let shared = DanmakuPreferences()

  enum Key {
    static let enabled = "video.danmaku.enabled"
    static let opacity = "dm.opacity"
    static let area = "dm.area"
    static let blocked = "dm.blocked"
    static let fontSize = "dm.fontSize"
    static let fullFontSize = "dm.fullFontSize"
    static let tap = "dm.tap"
  }

  /// 总开关。和内核 `PlayerSessionPreferences.bullets` 同键：关掉后分段拉取也会停。
  var isEnabled: Bool { didSet { defaults.set(isEnabled, forKey: Key.enabled) } }
  /// 叠加层不透明度（0.2...1）。只影响视图透明度，不触发重新布局。
  var opacity: Double { didSet { defaults.set(opacity, forKey: Key.opacity) } }
  /// 显示区域占比（0.25...1）。进入内核 `BulletLanes.count`，会触发重算。
  var area: Double { didSet { defaults.set(area, forKey: Key.area) } }
  /// 本地关键词屏蔽，换行分隔。进入内核 `DanmakuStyle.visible`。
  var blocked: String { didSet { defaults.set(blocked, forKey: Key.blocked) } }
  /// 内联播放字号（pt）。
  var fontSize: Double { didSet { defaults.set(fontSize, forKey: Key.fontSize) } }
  /// 全屏播放字号（pt）；和上游一致，两档字号分开保存。
  var fullFontSize: Double { didSet { defaults.set(fullFontSize, forKey: Key.fullFontSize) } }
  /// 点按弹幕时是否悬停/弹出详情。键沿用 `dm.tap`。
  var tapEnabled: Bool { didSet { defaults.set(tapEnabled, forKey: Key.tap) } }
  /// 内核的完整弹幕样式与屏蔽规则；改动会整条重新校验并写回。
  var style: DanmakuStyle { didSet { try? style.save(defaults) } }

  @ObservationIgnored private let defaults: UserDefaults

  init(defaults: UserDefaults = .standard) {
    self.defaults = defaults
    isEnabled = defaults.object(forKey: Key.enabled) as? Bool ?? true
    opacity = min(1, max(0.2, defaults.object(forKey: Key.opacity) as? Double ?? 1))
    area = min(1, max(0.25, defaults.object(forKey: Key.area) as? Double ?? 0.5))
    blocked = defaults.string(forKey: Key.blocked) ?? ""
    fontSize = min(30, max(10, defaults.object(forKey: Key.fontSize) as? Double ?? 15))
    fullFontSize = min(40, max(10, defaults.object(forKey: Key.fullFontSize) as? Double ?? 18))
    tapEnabled = defaults.object(forKey: Key.tap) as? Bool ?? true
    style = DanmakuStyle.decode(defaults.data(forKey: DanmakuStyle.key) ?? Data())
  }

  /// 恢复默认值（写回 `UserDefaults`，下一次界面刷新即生效）。
  func reset() {
    isEnabled = true
    opacity = 1
    area = 0.5
    blocked = ""
    fontSize = 15
    fullFontSize = 18
    tapEnabled = true
    style = DanmakuStyle()
  }

  /// 布局用的字号：内联 / 全屏分别取 `dm.fontSize` 与 `dm.fullFontSize`。
  func point(fullscreen: Bool) -> Double { fullscreen ? fullFontSize : fontSize }
}

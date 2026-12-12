// Split from LiLite Sources/PiliNative/Playback/UpscaleSession.swift lines 3-48: UpscaleMode + UpscaleSession; UpscaleButton view stays in the app layer.
import Combine
import Foundation

enum UpscaleMode: Int, CaseIterable, Identifiable {
  case off, efficiency, quality
  var id: Self { self }
  var label: String {
    switch self {
    case .off: return "关闭"
    case .efficiency: return "效率"
    case .quality: return "画质"
    }
  }
  var preset: String { self == .quality ? "quality" : "efficiency" }
}
@MainActor final class UpscaleSession: ObservableObject {
  static let key = "player.upscale"
  @Published private(set) var mode: UpscaleMode = .off
  @Published private(set) var note: String?
  @Published private(set) var activation = 0
  @Published private(set) var nativeRange = false
  func dynamicRange(_ quality: Int) {
    let hdr = [125, 126, 129].contains(quality)
    if nativeRange != hdr {
      nativeRange = hdr
      note = nil
    }
  }
  private var source: String?, animation = false
  func begin(id: String, anime: Bool) {
    guard source != id || animation != anime else { return }
    source = id
    animation = anime
    note = nil
    mode =
      anime
      ? (UpscaleMode(rawValue: UserDefaults.standard.integer(forKey: Self.key)) ?? .off) : .off
  }
  func choose(_ value: UpscaleMode) {
    activation &+= 1
    note = nil
    mode = value
    if animation && !UserDefaults.standard.bool(forKey: "play.temporaryPreferences") {
      UserDefaults.standard.set(value.rawValue, forKey: Self.key)
    }
  }
  func status(_ text: String?) { if note != text { note = text } }
}


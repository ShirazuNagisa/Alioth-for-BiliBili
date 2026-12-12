// Split from LiLite Sources/PiliNative/Playback/FullscreenChrome.swift lines 54-122: PlayerStreamInfo rendition description; fullscreen chrome views stay in the app layer.
import Foundation

struct PlayerStreamInfo: Equatable {
  var quality: Int
  var videoCodecs: String?, videoRate: Int?, width: Int?, height: Int?, frameRate: Double?
  var audioID: Int?, audioCodecs: String?
  init(quality: Int) { self.quality = quality }
  /// The single-file MP4 the site serves by default: always H.264 with AAC.
  static func progressive(_ quality: Int) -> Self {
    var info = Self(quality: quality)
    info.videoCodecs = "avc1"
    info.audioCodecs = "mp4a"
    return info
  }
  init(quality: Int, video: DashStream, audio: DashStream?) {
    self.quality = quality
    videoCodecs = video.codecs
    videoRate = video.bandwidth > 0 ? video.bandwidth : nil
    width = video.width
    height = video.height
    frameRate = video.frameRate
    audioID = audio?.id
    audioCodecs = audio?.codecs
  }
  static func shortName(_ q: Int) -> String {
    StreamQuality.name(q).split(separator: " ").first.map(String.init) ?? StreamQuality.name(q)
  }
  /// "4K HDR10", "1080P", "杜比视界".
  var headline: String {
    switch quality {
    case 125: return "HDR10"
    case 126: return "杜比视界"
    case 129: return "HDR Vivid"
    default: return Self.shortName(quality)
    }
  }
  /// "HEVC 10bit", "AVC", "AV1".
  var codecName: String? {
    guard let raw = videoCodecs?.lowercased(), !raw.isEmpty else { return nil }
    let parts = raw.split(separator: ".")
    if raw.hasPrefix("dvh") || raw.hasPrefix("dva") { return "杜比视界" }
    if raw.hasPrefix("hev") || raw.hasPrefix("hvc") {
      return parts.count > 1 && parts[1] == "2" ? "HEVC 10bit" : "HEVC"
    }
    if raw.hasPrefix("av01") { return parts.count > 3 && parts[3] == "10" ? "AV1 10bit" : "AV1" }
    if raw.hasPrefix("avc") { return "AVC" }
    return String(parts.first ?? "")
  }
  /// "9.84 Mbps".
  var rateText: String? {
    guard let videoRate else { return nil }
    let mbps = Double(videoRate) / 1_000_000
    return mbps.formatted(.number.precision(.fractionLength(mbps < 10 ? 2 : 1))) + " Mbps"
  }
  /// "3840×2160 · 60fps".
  var frameText: String? {
    var parts: [String] = []
    if let width, let height { parts.append("\(width)×\(height)") }
    if let frameRate { parts.append(Int(frameRate.rounded()).formatted() + "fps") }
    return parts.isEmpty ? nil : parts.joined(separator: " · ")
  }
  var audioName: String? {
    guard let raw = audioCodecs?.lowercased(), !raw.isEmpty else { return nil }
    if raw.hasPrefix("mp4a") { return "AAC" }
    if raw.hasPrefix("ec-3") || raw.hasPrefix("ec3") { return "E-AC-3" }
    if raw.hasPrefix("flac") || raw.hasPrefix("fla") { return "FLAC" }
    if raw.hasPrefix("opus") { return "Opus" }
    return raw.uppercased()
  }
  var audioDetail: String? { audioID.map(PlaybackOption.audioName) }
}

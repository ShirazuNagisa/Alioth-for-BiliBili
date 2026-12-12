// Split from LiLite Sources/PiliNative/Settings/Settings.swift lines 4-217 (PreferencesFile and SettingsView stay in the UI layer).
import Foundation
struct NativePrefs: Codable {
  var dynamicRegex: String?
  var hideGoods: Bool?
  var typeface: TypefaceChoice?
  var visualFPS: Int?
  var speeds: [Double]?
  var diagnosticLog: Bool?
  var hideLikeNotices: Bool?
  var version: Int = 1
  var appearance = "system"
  var accent = "rose"
  var themeSeed: Int?, paletteStyle: Int?, systemTint: Bool?
  var rate = 1.0
  var bullets = true
  var opacity = 1.0
  var area = 0.5
  var blocked = ""
  var remember: Bool? = true
  var quality: Int?, audioQuality: Int?, codec: String?, gravity: String?, subtitleSize: Double?,
    dmSize: Double?, fullDmSize: Double?
  var guestDevice: String?
  var scrollSpring: [Double]?
  var normalizer: String?, fallbackNormalizer: String?
  var videoSync: String?, autosync: String?
  var decoderChoices: String? = nil
  var apiProxy: APIProxy? = nil
  var vodLine: String? = nil
  var liveCDN: String? = nil
  var liveStream: [String]? = nil
  var sponsorEnabled: Bool?, sponsorAuto: Bool?, sponsorServer: String?, listenRepeat: String?
  var danmakuStyle: DanmakuStyle?
  var layout: NavigationLayout?
  var controls: PlayerPreferenceValues?
  var recommendation: RecommendationRules?
  var replyFilter: ReplyFilterRules?
  var networkMedia: NetworkMediaRules?
  var sponsorRules: SponsorRules?
  var episodeSkip: String?
  var historySync: Bool?
  var searchHistory = true
  static func current(_ d: UserDefaults = .standard) -> Self {
    var p = Self()
    p.appearance = d.string(forKey: "appearance") ?? p.appearance
    p.accent = d.string(forKey: "accent") ?? p.accent
    p.themeSeed = d.object(forKey: ThemeSeeds.seedKey) as? Int ?? ThemeSeeds.previous(d.string(forKey: "accent"))
    p.paletteStyle = d.object(forKey: ThemeSeeds.styleKey) as? Int ?? 10
    p.systemTint = d.bool(forKey: ThemeSeeds.systemKey)
    p.rate = d.object(forKey: "play.rate") as? Double ?? p.rate
    p.bullets = d.object(forKey: "video.danmaku.enabled") as? Bool ?? p.bullets
    p.opacity = d.object(forKey: "dm.opacity") as? Double ?? p.opacity
    p.area = d.object(forKey: "dm.area") as? Double ?? p.area
    p.blocked = d.string(forKey: "dm.blocked") ?? ""
    p.searchHistory = d.object(forKey: "search.save") as? Bool ?? true
    p.remember = d.object(forKey: "play.remember") as? Bool ?? true
    p.videoSync = d.string(forKey: PresentationMode.modeKey) ?? PresentationMode.system.rawValue
    p.autosync = d.string(forKey: PresentationMode.smoothingKey) ?? "0"
    p.quality = d.integer(forKey: "play.quality")
    p.audioQuality = d.integer(forKey: "play.audioQuality")
    p.dynamicRegex = d.string(forKey: "social.dynamicRegex")
    p.hideGoods = d.bool(forKey: "social.hideGoods")
    p.typeface = TypefaceChoice.current(d)
    p.visualFPS = d.integer(forKey: "display.fps")
    p.speeds = SpeedPresets.current(d)
    p.diagnosticLog = d.object(forKey: DiagnosticJournal.key) as? Bool ?? true
    p.hideLikeNotices = d.bool(forKey: "inbox.hideLikes")
    p.codec = d.string(forKey: "play.codec")
    p.gravity = d.string(forKey: "play.gravity")
    p.subtitleSize = d.object(forKey: "play.subtitleSize") as? Double ?? 16
    p.dmSize = d.object(forKey: "dm.fontSize") as? Double ?? 15
    p.fullDmSize = d.object(forKey: "dm.fullFontSize") as? Double ?? 18
    p.sponsorEnabled = d.bool(forKey: "sponsor.enabled")
    p.sponsorAuto = d.bool(forKey: "sponsor.auto")
    p.sponsorServer = d.string(forKey: "sponsor.server")
    p.guestDevice = MobileDeviceID.guest(d)
    p.scrollSpring = ScrollSpring.current(d).values
    p.normalizer = d.string(forKey: "audio.normalization") ?? "0"
    p.fallbackNormalizer = d.string(forKey: "audio.fallbackNormalization") ?? "0"
    p.decoderChoices = d.string(forKey: DecoderPreference.listKey) ?? "auto"
    p.apiProxy = APIProxy.current(d)
    p.vodLine = d.string(forKey: VODLine.key) ?? VODLine.backupUrl.rawValue
    p.liveCDN = d.string(forKey: "live.cdn")
    p.liveStream = d.stringArray(forKey: "live.stream")
    p.listenRepeat = d.string(forKey: "listen.repeat")
    p.historySync = d.object(forKey: "history.sync") as? Bool ?? true
    p.episodeSkip = d.string(forKey: "play.episodeSkip")
    p.danmakuStyle = DanmakuStyle.decode(d.data(forKey: DanmakuStyle.key) ?? Data())
    p.layout = NavigationLayout.current(d)
    p.controls = PlayerPreferenceValues.current(d)
    p.recommendation = RecommendationRules.current(d)
    p.replyFilter = ReplyFilterRules.current(d)
    p.sponsorRules = SponsorRules.current(d).padded()
    p.networkMedia = NetworkMediaRules.current(d)
    p.quality = p.networkMedia?.wifiVideo
    p.audioQuality = p.networkMedia?.wifiAudio
    return p
  }
  func validate() throws {
    guard version == 1, ["system", "light", "dark"].contains(appearance),
      ["rose", "blue", "orange", "purple"].contains(accent),
      themeSeed.map(ThemeSeeds.valid) ?? true, ThemeSeeds.styles.indices.contains(paletteStyle ?? 10),
      SpeedPresets.valid(rate), SpeedPresets.checked(speeds ?? SpeedPresets.defaults),
      (0...1).contains(opacity),
      (0.1...1).contains(area), blocked.utf8.count <= 16384
    else { throw ServiceError("备份包含不支持的设置") }
    guard PresentationMode(rawValue: videoSync ?? PresentationMode.system.rawValue) != nil,
      PresentationMode.validSmoothing(autosync ?? "0") != nil,
      PlaybackOption.qualities.contains(quality ?? 0),
      PlaybackOption.audio.contains(audioQuality ?? 0),
      PlaybackOption.codecs.contains(codec ?? "auto"),
      PlaybackOption.modes.contains(gravity ?? "fit"),
      (8...40).contains(subtitleSize ?? 16), (7.5...37.5).contains(dmSize ?? 15),
      (7.5...42).contains(fullDmSize ?? 18)
    else { throw ServiceError("备份包含不支持的播放设置") }
    if let base = sponsorServer {
      guard SelfHostedServiceURL.parse(base) != nil
      else { throw ServiceError("空降助手地址无效") }
    }
    if let guestDevice, !MobileDeviceID.valid(guestDevice) { throw ServiceError("设备标识无效") }
    if let scrollSpring, ScrollSpring(scrollSpring) == nil { throw ServiceError("回弹参数无效") }
    guard AudioFilterChoice.valid(normalizer ?? "0"), AudioFilterChoice.valid(fallbackNormalizer ?? "0") else {
      throw ServiceError("音量均衡参数无效")
    }
    if let decoderChoices, DecoderPreference.choices(decoderChoices) == nil {
      throw ServiceError("解码顺序无效")
    }
    _ = try apiProxy?.validated()
    if let vodLine, VODLine(rawValue: vodLine) == nil { throw ServiceError("视频线路无效") }
    if let liveCDN, LiveCDNOrigin(liveCDN) == nil { throw ServiceError("直播 CDN 地址无效") }
    if let liveStream, LiveFormat(liveStream) == nil { throw ServiceError("直播格式无效") }
    if let listenRepeat, AudioSequence(rawValue: listenRepeat) == nil {
      throw ServiceError("播放顺序无效")
    }
    guard EpisodeSkipMode(rawValue: episodeSkip ?? "once") != nil else {
      throw ServiceError("片头片尾设置无效")
    }
    if let dynamicRegex, !dynamicRegex.isEmpty {
      _ = try NSRegularExpression(pattern: dynamicRegex, options: .caseInsensitive)
    }
    try typeface?.validate()
    guard (0...1000).contains(visualFPS ?? 0) else { throw ServiceError("刷新率设置无效") }
    try layout?.validate()
    try danmakuStyle?.validate()
    try controls?.validate()
    try recommendation?.validate()
    try replyFilter?.validate()
    try networkMedia?.validate()
    try sponsorRules?.validate()
  }
  func apply(_ d: UserDefaults = .standard) throws {
    try validate()
    let encoder = JSONEncoder()
    let sponsorBytes = try encoder.encode((sponsorRules ?? .legacy(sponsorAuto)).padded())
    let mediaBytes = try encoder.encode(
      networkMedia ?? .legacy(video: quality, audio: audioQuality, codec: codec))
    let recommendationBytes = try recommendation.map(encoder.encode)
    let styleBytes = try danmakuStyle.map(encoder.encode)
    let replyBytes = try replyFilter.map(encoder.encode)
    let layoutBytes = try layout.map(encoder.encode)
    let fonts = typeface ?? .standard
    let fontBytes = try fonts.encoded()
    let speedBytes = try encoder.encode((speeds ?? SpeedPresets.defaults).sorted())
    d.set(sponsorBytes, forKey: SponsorRules.key)
    d.set(mediaBytes, forKey: NetworkMediaRules.key)
    if let recommendationBytes { d.set(recommendationBytes, forKey: RecommendationRules.key) }
    if let replyBytes { d.set(replyBytes, forKey: ReplyFilterRules.key) }
    if let styleBytes { d.set(styleBytes, forKey: DanmakuStyle.key) }
    if let layoutBytes { d.set(layoutBytes, forKey: NavigationLayout.key) }
    d.set(dynamicRegex ?? "", forKey: "social.dynamicRegex")
    d.set(hideGoods ?? false, forKey: "social.hideGoods")
    d.set(fontBytes, forKey: TypefaceChoice.key)
    d.set(visualFPS ?? 0, forKey: "display.fps")
    controls?.apply(d)
    d.set(speedBytes, forKey: SpeedPresets.key)
    d.set(diagnosticLog ?? true, forKey: DiagnosticJournal.key)
    d.set(hideLikeNotices ?? false, forKey: "inbox.hideLikes")
    d.set(episodeSkip ?? "once", forKey: "play.episodeSkip")
    d.set(videoSync ?? PresentationMode.system.rawValue, forKey: PresentationMode.modeKey)
    d.set(String(PresentationMode.validSmoothing(autosync ?? "0") ?? 0), forKey: PresentationMode.smoothingKey)
    d.set(quality ?? 0, forKey: "play.quality")
    d.set(audioQuality ?? 0, forKey: "play.audioQuality")
    d.set(codec ?? "auto", forKey: "play.codec")
    d.set(gravity ?? "fit", forKey: "play.gravity")
    d.set(subtitleSize ?? 16, forKey: "play.subtitleSize")
    d.set(dmSize ?? 15, forKey: "dm.fontSize")
    d.set(fullDmSize ?? 18, forKey: "dm.fullFontSize")
    d.set(sponsorEnabled ?? false, forKey: "sponsor.enabled")
    d.set(sponsorAuto ?? false, forKey: "sponsor.auto")
    d.set(sponsorServer ?? "https://www.bsbsb.top", forKey: "sponsor.server")
    if let guestDevice { d.set(guestDevice, forKey: MobileDeviceID.guestKey) }
    if let scrollSpring { d.set(scrollSpring, forKey: ScrollSpring.key) }
    d.set(normalizer ?? "0", forKey: "audio.normalization")
    d.set(fallbackNormalizer ?? "0", forKey: "audio.fallbackNormalization")
    d.set(decoderChoices, forKey: DecoderPreference.listKey)
    if let apiProxy { try apiProxy.save(d) }
    d.set(vodLine, forKey: VODLine.key)
    d.set(liveCDN.flatMap { LiveCDNOrigin($0)?.base.absoluteString }, forKey: "live.cdn")
    d.set(liveStream, forKey: "live.stream")
    d.set(listenRepeat ?? "顺序播放", forKey: "listen.repeat")
    d.set(appearance, forKey: "appearance")
    d.set(accent, forKey: "accent")
    d.set(themeSeed ?? ThemeSeeds.previous(accent), forKey: ThemeSeeds.seedKey)
    d.set(paletteStyle ?? 10, forKey: ThemeSeeds.styleKey)
    d.set(systemTint ?? false, forKey: ThemeSeeds.systemKey)
    d.set(rate, forKey: "play.rate")
    d.set(bullets, forKey: "video.danmaku.enabled")
    d.set(opacity, forKey: "dm.opacity")
    d.set(area, forKey: "dm.area")
    d.set(blocked, forKey: "dm.blocked")
    d.set(searchHistory, forKey: "search.save")
    d.set(historySync ?? true, forKey: "history.sync")
    d.set(remember ?? true, forKey: "play.remember")
  }
}

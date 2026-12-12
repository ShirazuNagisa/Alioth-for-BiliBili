// Split from LiLite Sources/PiliNative/Settings/PlaybackPreferences.swift (UI panel stays upstream).
import Foundation
struct PlayerPreferenceValues: Codable {
  static let flags = [
    "play.guestPublicHD", "network.negotiateHTTP2", "network.allowInvalidCertificates", "decoder.hardware", "play.temporaryPreferences", "player.longControls", "player.shrink",
    "player.edgeToEdge", "play.systemMedia", "layout.horizontal", "layout.member",
    "layout.verticalMedia", "social.waterfall",
    "vod.independentAudio", "vod.speedTest", "appearance.decorate", "emote.preview",
    "reply.wordSearch", "web.external", "reply.openFirst", "discovery.pgcTimeline",
    "creator.shop", "images.live", "images.sidePreview",
    "images.silentSave", "images.longMenu",
    "live.paidFullscreen", "live.medal", "dm.tap", "feed.hotEntrances", "feed.mobile",
    "feed.keepPrevious",
    "feed.retainedTip", "feed.featuredFirst",
    "search.defaultWord", "detail.online",
    "dm.quietPiP", "play.preinitialize", "play.pauseWhenBackground", "updates.automatic", "player.scrollVolume", "player.keyboard", "appearance.pureBlack", "detail.dark", "theater.battery",
    "theater.actionBar",
    "play.reverseFirst", "detail.argue",
    "detail.expandIntro", "detail.expandWide",
    "badge.periodic",
    "social.verifyReply", "social.verifyPost", "social.dispute",
    "social.interaction",
    "social.actionBar", "social.allFollowed",
    "social.expandLive",
    "play.onEntry", "play.background", "play.continuePart", "library.playAll", "detail.quickFav",
    "ui.haptics", "reply.save",
    "reply.edgeDismiss", "reply.composerAutoHide",
    "detail.episodeReplies",
    "search.hot", "search.picks", "search.suggest", "live.showChat",
    "player.quickDouble", "player.slideLevels", "player.doubleSpeed", "player.relativeSeek", "player.seekCurve",
    "detail.summary", "detail.chapters", "detail.related", "detail.replies", "detail.coinLike",
    "theater.autoEnter", "theater.autoExit", "theater.swipe", "theater.reverseSwipe",
    "theater.lockButton", "theater.captureButton", "play.autoPiP", "caption.drag",
    "player.seekPreview", "player.trend",
  ]
  static let limits: [String: ClosedRange<Double>] = [
    "player.upscale": 0...2,
    "player.bottomProgress": 0...3,
    "play.bufferMB": 0...512, "live.bufferMB": 0...512,
    "reading.bodyPercent": 10...90, "social.upPanelPosition": 0...4,
    "creator.initialSection": 0...7,
    "images.nightTint": 0...4_294_967_295, "ui.toastOpacity": 0...1,
    "grid.recommendWidth": 150...500, "grid.cardWidth": 150...500,
    "badge.dynamicMode": 0...2, "badge.messageMode": 0...2, "badge.minutes": 1...1440,
    "badge.messageMask": 0...31,
    "social.defaultFeed": 0...3,
    "play.bufferSeconds": 0...3600, "live.bufferSeconds": 0...3600,
    "play.repeat": 0...4, "theater.orientation": 0...4,
    "reply.mainSort": 0...1, "reply.detailSort": 0...1,
    "images.quality": 1...100, "images.previewQuality": 1...100, "live.paidMode": 0...2,
    "live.paidOpacity": 0.1...1, "live.paidScale": 0.1...1,
    "live.paidWidth": 25...Double.greatestFiniteMagnitude,
    "layout.pageMotion": 0...16, "gesture.horizontalThreshold": 0...200, "list.refreshDisplacement": 10...100, "layout.interfaceScale": 0.5...2,
    "audio.gainPercent": 100...300, "player.seekStep": 1...180, "player.slideRange": 1...600,
    "player.holdSpeed": Double(Float.leastNonzeroMagnitude)...Double(Float.greatestFiniteMagnitude),
    "images.cacheBytes": 0...1_048_574_951_424,
    "follow.sort": 0...1, "network.retryCount": 0...8, "network.retryDelay": 0...1000,
    "caption.preference": 0...3, "caption.fullSize": 8...60, "caption.horizontal": 0...120,
    "caption.bottom": 0...200,
    "caption.opacity": 0...1, "caption.weight": 1...9, "caption.stroke": 0...5,
  ]
  var flags: [String: Bool], numbers: [String: Double]
  var quickFolder: String? = nil
  static func current(_ d: UserDefaults) -> Self {
    .init(
      flags: Dictionary(
        uniqueKeysWithValues: Self.flags.compactMap { k in
          (d.object(forKey: k) as? Bool).map { (k, $0) }
        }),
      numbers: Dictionary(
        uniqueKeysWithValues: limits.keys.compactMap { k in
          (d.object(forKey: k) as? NSNumber).map { (k, $0.doubleValue) }
        }), quickFolder: d.string(forKey: "detail.quickFolder").flatMap { $0.isEmpty ? nil : $0 })
  }
  func validate() throws {
    guard
      [
        "images.quality", "images.previewQuality", "reply.mainSort", "reply.detailSort",
        "images.nightTint", "badge.dynamicMode", "badge.messageMode", "badge.messageMask",
        "player.upscale", "player.bottomProgress", "badge.minutes", "social.upPanelPosition",
        "creator.initialSection",
        "social.defaultFeed", "play.repeat", "theater.orientation", "follow.sort",
        "network.retryCount",
        "network.retryDelay", "caption.preference",
      ].allSatisfy({
        k in
        numbers[k].map { Int(exactly: $0) != nil } ?? true
      }), numbers["live.paidMode"].map({ Int(exactly: $0) != nil }) ?? true,
      quickFolder.map({ text in Int64(text).map { $0 > 0 && String($0) == text } == true }) ?? true,
      flags.keys.allSatisfy(Self.flags.contains),
      numbers.allSatisfy({ Self.limits[$0.key]?.contains($0.value) == true })
    else { throw ServiceError("播放偏好超出可用范围") }
  }
  func apply(_ d: UserDefaults) {
    d.set(quickFolder, forKey: "detail.quickFolder")
    for k in Self.flags {
      if let v = flags[k] { d.set(v, forKey: k) } else { d.removeObject(forKey: k) }
    }
    for k in Self.limits.keys {
      if let v = numbers[k] { d.set(v, forKey: k) } else { d.removeObject(forKey: k) }
    }
  }
}

// Split from LiLite Sources/PiliNative/Social/EmoteInput.swift lines 4-14: SiteEmote/EmotePack models only; palette and editor views stay in the app layer.
import Foundation

struct SiteEmote: Decodable {
  struct Meta: Decodable { let size: Int?, alias: String? }
  let text: String?, url: String?, meta: Meta?
  var jump_url: String? = nil
  var jump_title: String? = nil
  var webp_url: String? = nil, gif_url: String? = nil
  var moving: URL? { [webp_url, gif_url].compactMap { $0.flatMap(httpsURL) }.first }
}
private struct EmotePack: Decodable {
  let id: Int?, text: String?, type: Int?, url: String?, emote: [SiteEmote]?
}

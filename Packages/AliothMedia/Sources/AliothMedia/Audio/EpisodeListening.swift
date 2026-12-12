// Split from LiLite Sources/PiliNative/Audio/EpisodeListening.swift lines 3-26: ListenEpisodeReference and ListenTrack builders; EpisodeListenButton view stays in the app layer.
import Foundation

struct ListenEpisodeReference: Codable, Equatable {
  let id: Int64, course: Bool
  var aid: Int64?, preview: Bool?, barred: Bool?
}
extension SeasonInfo.Episode {
  var listenBV: String { bvid.isEmpty ? (aid.flatMap(ArchiveNumber.bv) ?? "") : bvid }
}
extension ListenTrack {
  init(_ ep: SeasonInfo.Episode, course: Bool, show: String?, origin: ListenOrigin? = nil) {
    let name = [show, ep.label].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: " · ")
    self.init(
      .preview(id: ep.listenBV, title: name, cover: ep.cover ?? "", author: nil), cid: ep.cid,
      origin: origin)
    self.episodeSource = .init(
      id: ep.id, course: course, aid: ep.aid, preview: ep.preview, barred: ep.barred)
  }
  var episode: SeasonInfo.Episode? {
    guard let s = episodeSource else { return nil }
    return .init(
      cover: cover, aid: s.aid ?? ArchiveNumber.av(bvid), id: s.id, cid: cid, bvid: bvid,
      title: title,
      long_title: nil, badge: nil, preview: s.preview ?? false, barred: s.barred ?? false)
  }
}

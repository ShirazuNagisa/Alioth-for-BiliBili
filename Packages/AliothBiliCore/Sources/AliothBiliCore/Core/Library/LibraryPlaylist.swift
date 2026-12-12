// Split from LiLite Sources/PiliNative/Library/LibraryPlaylist.swift lines 4-64: CloudEntry.libraryPoint + LibraryPlaylistSignature only; playlist views stay in the app layer.
import CryptoKit
import Foundation

extension CloudEntry {
  var libraryPoint: ArchiveStart? {
    if case .later(let m) = self, let cid = m.cid, cid > 0, let t = m.progress, t != 0 {
      return .init(cid: cid, seconds: Double(max(0, t)))
    }
    return nil
  }
  var queueTarget: SharedLink? {
    switch self {
    case .sharedItem(let r):
      guard r.sharedSelectable else { return nil }
      if let ep = r.sharedEpisode { return .episode(ep) }
      return r.genuineBV.map { .video($0, nil) }
    case .video(let v): return v.bvid.isEmpty ? nil : .video(v.bvid, nil)
    case .later(let l):
      switch l.route {
      case .episode(let e): return .episode(e)
      case .video(let b, let p): return .video(b, p)
      default: return nil
      }
    case .favorite(let f):
      switch f.route {
      case .video(let b, let p): return .video(b, p)
      case .archive(let a, let p): return ArchiveNumber.bv(a).map { .video($0, p) }
      case .episode(let e): return .episode(e)
      default: return nil
      }
    }
  }
  var queueSubtitle: String {
    let author: String?
    let seconds: Int?
    switch self {
    case .sharedItem(let r):
      author = r.upper?.name
      seconds = r.duration
    case .later(let l): return l.caption
    case .video(let v):
      author = v.owner?.name
      seconds = v.duration
    case .favorite(let f):
      author = f.upper?.name
      seconds = f.duration
    }
    return [author, seconds.map { clockText(Double($0)) }].compactMap { $0 }.filter { !$0.isEmpty }
      .joined(separator: " · ")
  }
  var queueCover: URL? {
    switch self {
    case .sharedItem(let r): r.cover.flatMap(httpsURL)
    case .later(let l): l.cover
    case .video(let v): v.cover
    case .favorite(let f): f.cover.flatMap(httpsURL)
    }
  }
}
enum LibraryPlaylistSignature {
  static func key(_ str: String) -> String {
    SHA256.hash(data: Data(str.utf8)).map { String(format: "%02x", $0) }.joined()
  }
}

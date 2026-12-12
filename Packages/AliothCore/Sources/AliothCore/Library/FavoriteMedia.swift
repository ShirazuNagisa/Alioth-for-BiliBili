// Split from LiLite Sources/PiliNative/Library/FavoriteMedia.swift: FavoriteMedia/FavoriteSort models, BiliAPI favorite extensions (3-53), CloudEntry id/title (87-107; its @ViewBuilder link/label views stay in the app layer), Page.transform (167-172).
import Foundation

struct FavoriteMedia: Decodable, Identifiable {
  struct Upper: Decodable { let name: String?, mid: Int64? }
  struct Stats: Decodable { let play: Int64?, danmaku: Int64? }
  let number: Int64, type: Int
  let title: String?, cover: String?, intro: String?, bvid: String?, bv_id: String?, attr: Int?,
    duration: Int?, upper: Upper?, fav_time: Int64?, cnt_info: Stats?
  enum CodingKeys: String, CodingKey {
    case number = "id"
    case type, title, cover, intro, bvid, bv_id, attr, duration, upper, fav_time, cnt_info
  }
  var id: String { "\(number):\(type)" }
  var unavailable: Bool { attr == 1 || attr == 9 }
  var displayName: String { title ?? (unavailable ? "已失效的收藏" : "收藏内容") }
  var route: SharedLink? {
    guard number > 0 else { return nil }
    if unavailable { return upper?.mid.flatMap { $0 > 0 ? SharedLink.creator($0) : nil } }
    switch type {
    case 12: return .song(number)
    case 24: return .episode(number)
    default:
      if let bv = bvid ?? bv_id, case .video? = SharedLink.parse(bv) { return .video(bv, 1) }
      return type == 2 ? .archive(number, 1) : nil
    }
  }
}
enum FavoriteSort: String, CaseIterable {
  case mtime, view, pubtime
  var label: String {
    switch self {
    case .mtime: "最近收藏"
    case .view: "最多播放"
    case .pubtime: "最近投稿"
    }
  }
}
extension BiliAPI {
  func favoriteMedia(
    _ folder: Int64, page: Int, term: String, order: FavoriteSort = .mtime, user: String? = nil,
    across: Bool = false
  ) async throws -> Page<FavoriteMedia> {
    struct Result: Decodable { let medias: [FavoriteMedia]?, has_more: Bool? }
    let r = try await read(
      "/x/v3/fav/resource/list",
      [
        "media_id": String(folder), "pn": String(page), "ps": "20", "keyword": term,
        "order": order.rawValue, "type": across ? "1" : "0", "tid": "0", "platform": "web",
      ], expectedAccount: user, as: Result.self)
    let rows = r.medias ?? []
    return .init(items: rows, next: !rows.isEmpty && r.has_more == true ? String(page + 1) : nil)
  }
}

enum CloudEntry: Identifiable {
  case sharedItem(CreatorCursorMedia)
  case video(Video)
  case favorite(FavoriteMedia)
  case later(LaterMedia)
  var id: String {
    switch self {
    case .sharedItem(let v): v.displayID
    case .video(let v): v.historyKey ?? v.id
    case .later(let l): l.id
    case .favorite(let f): f.id
    }
  }
  var title: String {
    switch self {
    case .sharedItem(let v):v.title ?? "视频"
    case .video(let v): v.title
    case .later(let l): l.name
    case .favorite(let f): f.displayName
    }
  }
}

extension Page {
  func transform<New>(_ f: (Item) -> New) -> Page<New> {
    Page<New>(items: items.map(f), next: next)
  }
}

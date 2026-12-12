// Split from LiLite Sources/PiliNative/Account/ProfileShelf.swift lines 3-58: BiliAPI.profileShelf only; ProfileShelf view stays in the app layer.
import Foundation
extension BiliAPI {
  func profileShelf(_ section: MineSection, uid: String, cursor: String?) async throws -> Page<
    ProfileShelfItem
  > {
    let p = Int(cursor ?? "1") ?? 1
    switch section {
    case .later:
      let response = try await later(page: p, keyword: "", uid: uid)
      return .init(
        items: response.items.map { v in
          .init(
            id: v.id, title: v.name, caption: v.caption, cover: v.cover,
            target: v.route.map(ProfileShelfItem.Target.link) ?? .unavailable(v.id))
        }, next: response.next, reportedTotal: response.reportedTotal)
    case .favorite, .subscribed:
      struct PageData: Decodable {
        struct Row: Decodable {
          let id: Int64, title: String?, cover: String?, type: Int?, state: Int?, media_count: Int?
        }
        let list: [Row]?, has_more: Bool?, count: Int?
      }
      var q = ["up_mid": uid, "pn": String(p), "ps": "20"]
      if section == .subscribed { q["platform"] = "web" }
      let reply = try await read(
        section == .favorite ? "/x/v3/fav/folder/created/list" : "/x/v3/fav/folder/collected/list",
        q, expectedAccount: uid, as: PageData.self)
      let raw = reply.list ?? []
      return .init(
        items: raw.filter { $0.id > 0 }.map { row in
          let key = "\(row.type ?? 0):\(row.id)"
          let kind = row.type == 21 ? "合集" : "收藏夹"
          return .init(
            id: key, title: row.title ?? kind,
            caption: row.state == 1 ? "已失效" : "\(kind) · \(row.media_count ?? 0) 项",
            cover: row.cover.flatMap(httpsURL),
            target: row.state == 1
              ? .unavailable(key) : row.type == 21 ? .season(row.id) : .folder(row.id))
        },
        next: !raw.isEmpty
          && (reply.has_more ?? reply.count.map { p * 20 < $0 } ?? (raw.count == 20))
          ? String(p + 1) : nil, reportedTotal: reply.count)
    case .history:
      let fields = cursor?.split(separator: ":").map(String.init) ?? []
      let page = try await read(
        "/x/web-interface/history/cursor",
        ["type": "all", "ps": "20", "max": fields.first ?? "0", "view_at": fields.last ?? "0"],
        expectedAccount: uid, as: MineHistoryPage.self)
      let raw = page.list ?? []
      let next = page.cursor.flatMap { point -> String? in
        guard let oid = point.max, let at = point.view_at, at > 0 else { return nil }
        return "\(oid):\(at)"
      }
      return .init(items: raw.compactMap(\.entry), next: raw.isEmpty || next == cursor ? nil : next)
    }
  }
}

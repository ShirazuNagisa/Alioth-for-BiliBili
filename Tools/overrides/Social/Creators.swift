// Split from LiLite Sources/PiliNative/Social/Creators.swift lines 1-62: Creator/FollowGroup models and BiliAPI follow extensions; all views stay in the app layer.

struct Creator: Decodable, Identifiable {
  let mid: Int64
  let uname: String?
  let face: String?
  let sign: String?
  var mtime: Int64? = nil
  var id: Int64 { mid }
}
struct FollowGroup: Decodable, Identifiable {
  let tagid: Int
  let name: String?
  let count: Int?
  var tip: String? = nil
  var id: Int { tagid }
}
extension BiliAPI {
  func connections(uid: String, fans: Bool, page: Int, term: String, order: Int = 0,expectedAccount:String?=nil) async throws
    -> Page<Creator>
  {
    struct List: Decodable {
      let list: [Creator]?
      let total: Int?
    }
    let search = !fans && !term.isEmpty
    var query = ["vmid": uid, "pn": String(page), "ps": "20", "order": "desc"]
    if search {
      query["name"] = term
    } else if !fans {
      query["order_type"] = order == 1 ? "attention" : ""
    }
    let r = try await read(
      search
        ? "/x/relation/followings/search" : fans ? "/x/relation/fans" : "/x/relation/followings",
      query,expectedAccount:expectedAccount,as: List.self)
    return Page(items: r.list ?? [], next: page * 20 < (r.total ?? 0) ? "\(page+1)" : nil)
  }
  func uploads(uid: Int64, page: Int, keyword: String) async throws -> Page<Video> {
    struct Result: Decodable {
      struct List: Decodable {
        struct Item: Decodable {
          let bvid: String, title: String, pic: String
          let author: String?
        }
        let vlist: [Item]?
      }
      struct Count: Decodable { let count: Int? }
      let list: List?
      let page: Count?
    }
    let r = try await read(
      "/x/space/wbi/arc/search",
      try await sign([
        "mid": "\(uid)", "pn": "\(page)", "ps": "25", "keyword": keyword, "order": "pubdate",
      ]), as: Result.self)
    return Page(
      items: (r.list?.vlist ?? []).map {
        .preview(id: $0.bvid, title: $0.title, cover: $0.pic, author: $0.author)
      }, next: page * 25 < (r.page?.count ?? 0) ? "\(page+1)" : nil)
  }
}

// Split from LiLite Sources/PiliNative/Discover/ArticleReader.swift lines 3-209: ReadingDocument model and BiliAPI.reading services; ArticleReader/ArticleCollection views stay in the app layer.
import Foundation

struct ReadingDocument {
  var title = "专栏", author = "", blocks: [ArticleBlock] = []
  struct Community: Identifiable {
    let id: Int64, name: String, face: URL?, detail: String, url: URL?
  }
  var communities: [Community] = []
  var collectionTitle: String?, collectionInfo: String?
  var lead: [GalleryPicture] = []
  var shareCover: URL?, published: Int64?, restriction: ArticleResource?
  var comments: Int64?, forwards: Int64?
  var signature: ReplyAuthor?, liked: Bool?, favorite: Bool?, likes: Int64?, favorites: Int64?
  static func number(_ value: Any?) -> Int64? {
    (value as? NSNumber)?.int64Value ?? (value as? String).flatMap(Int64.init)
  }
  static func flag(_ value: Any?) -> Bool? {
    switch value {
    case let n as NSNumber: return n.boolValue
    case let s as String:
      if ["1", "STATE_LIKE", "true"].contains(s) { return true }
      if ["0", "STATE_NONE", "STATE_UNLIKE", "false"].contains(s) { return false }
      return nil
    default: return nil
    }
  }
  var authorID: Int64?, collection: Int64?, commentID: Int64?, commentType = 12
  var opus: String?, article: Int64?
}
extension BiliAPI {
  func reading(article: Int64, expectedAccount: String? = nil, resolveRedirect: Bool = true)
    async throws -> ReadingDocument
  {
    guard article > 0 else { throw ServiceError("专栏编号无效") }
    if resolveRedirect {
      let origin = URL(string: "https://www.bilibili.com/read/cv\(article)/")!
      var head = URLRequest(url: origin, timeoutInterval: 5)
      head.httpMethod = "HEAD"
      head.httpShouldHandleCookies = false
      if let (_, res) = try? await session.data(for: head), let h = res as? HTTPURLResponse {
        let location =
          h.value(forHTTPHeaderField: "Location").flatMap {
            URL(string: $0, relativeTo: origin)?.absoluteURL
          } ?? h.url
        if let u = location, case .opus(let op) = SharedLink.parse(u.absoluteString) {
          return try await reading(opus: op, expectedAccount: expectedAccount)
        }
      }
      try Task.checkCancellation()
    }
    let d = try await dynamicData(
      "/x/article/view",
      try await sign(["id": String(article), "gaia_source": "main_web", "web_location": "333.976"]),
      expectedAccount: expectedAccount)
    var doc = ReadingDocument()
    if let actual = ReadingDocument.number(d["id"]), actual != article {
      throw ServiceError("专栏编号不匹配")
    }
    doc.published = ReadingDocument.number(d["publish_time"])
    doc.shareCover = (d["origin_image_urls"] as? [String])?.first.flatMap(GalleryPicture.source)
    doc.article = article
    doc.commentID = article
    doc.title = d["title"] as? String ?? "专栏"
    doc.opus = d["dyn_id_str"] as? String
    let author = d["author"] as? ArticleBody.Object
    doc.author = author?["name"] as? String ?? ""
    doc.authorID = ReadingDocument.number(author?["mid"])
    doc.signature = author.map(ReplyAuthor.init(dynamic:))
    doc.collection = ((d["list"] as? ArticleBody.Object)?["id"] as? NSNumber)?.int64Value
    if let p = ((d["opus"] as? ArticleBody.Object)?["content"] as? ArticleBody.Object)?[
      "paragraphs"] as? [ArticleBody.Object]
    {
      doc.blocks = ArticleBody.opus(p)
    }
    if doc.blocks.isEmpty, ReadingDocument.number(d["type"]) == 3 {
      if let ops = d["ops"] as? [ArticleBody.Object] {
        doc.blocks = ArticleBody.legacyOps(ops)
      } else if let raw = d["content"] as? String, let data = raw.data(using: .utf8),
        let parsed = try? JSONSerialization.jsonObject(with: data)
      {
        let ops =
          (parsed as? [ArticleBody.Object]) ?? (parsed as? ArticleBody.Object)?["ops"]
          as? [ArticleBody.Object] ?? []
        doc.blocks = ArticleBody.legacyOps(ops)
      }
    }
    if doc.blocks.isEmpty, ReadingDocument.number(d["type"]) != 3,
      let html = d["content"] as? String
    {
      doc.blocks = ArticleBody.html(html)
    }
    guard !doc.blocks.isEmpty else { throw ServiceError("专栏正文暂不可用") }
    if let info = try? await dynamicData(
      "/x/article/viewinfo",
      try await sign([
        "id": String(article), "mobi_app": "pc", "from": "web", "gaia_source": "main_web",
      ]),
      expectedAccount: expectedAccount)
    {
      if doc.title == "专栏", let t = info["title"] as? String { doc.title = t }
      if doc.shareCover == nil {
        doc.shareCover = (info["origin_image_urls"] as? [String])?.first.flatMap(
          GalleryPicture.source)
      }
      let stats = info["stats"] as? ArticleBody.Object
      doc.favorite = ReadingDocument.flag(info["favorite"])
      doc.liked = ReadingDocument.flag(info["is_like"] ?? info["like"])
      doc.likes = ReadingDocument.number(stats?["like"])
      doc.favorites = ReadingDocument.number(stats?["favorite"])
      doc.comments = ReadingDocument.number(stats?["reply"])
      doc.forwards = ReadingDocument.number(stats?["share"])
    }
    return doc
  }
  func reading(opus: String, expectedAccount: String? = nil) async throws -> ReadingDocument {
    typealias Map = ArticleBody.Object
    let d = try await dynamicData(
      "/x/polymer/web-dynamic/v1/opus/detail",
      try await sign([
        "id": opus, "timezone_offset": String(-TimeZone.current.secondsFromGMT() / 60),
        "features": "htmlNewStyle,articleEnhance,cardsEnhance,ugcDelete,editable",
      ]), expectedAccount: expectedAccount)
    if let aid = ReadingDocument.number((d["fallback"] as? Map)?["id"]), aid > 0 {
      return try await reading(
        article: aid, expectedAccount: expectedAccount, resolveRedirect: false)
    }
    guard let item = d["item"] as? Map, let modules = item["modules"] as? [Map] else {
      throw ServiceError("图文暂不可用")
    }
    var doc = ReadingDocument()
    if let actual = item["id_str"] as? String, actual != opus { throw ServiceError("图文编号不匹配") }
    doc.opus = opus
    doc.title = "图文"
    if let basic = item["basic"] as? Map {
      if let oid = ReadingDocument.number(basic["comment_id_str"]), oid > 0,
        let type = ReadingDocument.number(basic["comment_type"]).flatMap(Int.init(exactly:)),
        type > 0
      {
        doc.commentID = oid
        doc.commentType = type
      }
    }
    for m in modules {
      if let b = m["module_blocked"] as? Map {
        let button = b["button"] as? Map
        let url = (button?["jump_url"] as? String).flatMap(httpsURL)
        doc.restriction = .init(
          title: b["title"] as? String ?? "内容受限",
          detail: [b["hint_message"] as? String, button?["text"] as? String].compactMap { $0 }
            .joined(separator: " · "), cover: nil, target: url.map(RichNode.Target.url))
      }
      if let t = (m["module_title"] as? Map)?["text"] as? String { doc.title = t }
      if let a = m["module_author"] as? Map {
        doc.published = ReadingDocument.number(a["pub_ts"])
        doc.author = a["name"] as? String ?? ""
        doc.authorID = ReadingDocument.number(a["mid"])
        doc.signature = ReplyAuthor(dynamic: a)
      }
      if let display = (m["module_top"] as? Map)?["display"] as? Map,
        let pics = (display["album"] as? Map)?["pics"] as? [Map]
      {
        doc.lead = pics.compactMap(GalleryPicture.init)
      }
      if let stats = m["module_stat"] as? Map {
        doc.comments = ReadingDocument.number((stats["comment"] as? Map)?["count"])
        doc.forwards = ReadingDocument.number((stats["forward"] as? Map)?["count"])
        let like = stats["like"] as? Map
        let favorite = stats["favorite"] as? Map
        doc.liked = ReadingDocument.flag(like?["status"])
        doc.favorite = ReadingDocument.flag(favorite?["status"])
        doc.likes = ReadingDocument.number(like?["count"])
        doc.favorites = ReadingDocument.number(favorite?["count"])
      }
      if let tribes = (m["module_tribee"] as? Map)?["items"] as? [Map] {
        doc.communities = tribes.compactMap { t in
          guard let id = ReadingDocument.number(t["tribee_id"]), id > 0,
            let name = t["name"] as? String
          else { return nil }
          return ReadingDocument.Community(
            id: id, name: name + (t["suffix"] as? String ?? ""),
            face: (t["face_url"] as? String).flatMap(GalleryPicture.source),
            detail: [t["dyn_count_text"] as? String, t["latest_time_text"] as? String].compactMap {
              $0
            }.joined(separator: " · "), url: (t["jump_url"] as? String).flatMap(httpsURL))
        }
      }
      if let c = m["module_collection"] as? Map {
        doc.collectionTitle = c["title"] as? String
        doc.collectionInfo = [c["name"] as? String, c["count"] as? String].compactMap { $0 }.joined(
          separator: " · ")
        doc.collection =
          (c["id"] as? NSNumber)?.int64Value ?? (c["id"] as? String).flatMap(Int64.init)
      }
      if let list = (m["module_content"] as? Map)?["paragraphs"] as? [Map] {
        doc.blocks += ArticleBody.opus(list)
      }
    }
    if let restriction = doc.restriction {
      doc.blocks = [.card(restriction)]
      doc.lead = []
      doc.commentID = nil
      doc.communities = []
      doc.collection = nil
      return doc
    }
    guard !doc.blocks.isEmpty || !doc.lead.isEmpty else { throw ServiceError("这篇图文暂无可显示的正文") }
    return doc
  }
}

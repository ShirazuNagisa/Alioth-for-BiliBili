// Split from LiLite Sources/PiliNative/Social/Discussion.swift lines 5-235: Reply model, ReplyFilter.accepts, BiliAPI reply service; Discussion view stays in the app layer.
import Foundation
import AliothWire

struct Reply: Identifiable, Decodable {
  let rpid: Int64
  private let author: ServiceID?, rootID: ServiceID?, parentID: ServiceID?
  var mid: Int64? { author?.number }
  var threadRoot: Int64 {
    if let n = rootID?.number, n > 0 { return n }
    return id
  }
  var parent: Int64? { parentID?.number.flatMap { $0 > 0 ? $0 : nil } }
  var authorPinned = false, otherPinned = false, optionLabel: String?, optionID: Int64?,
    cardLabels = [String]()
  var dialogID: Int64?, initialTranslation: Content?
  var translateEnabled = false, showTranslation = false
  var previews: [Reply] = []
  var location = "", likedByOwner = false, repliedByOwner = false
  var nested: Bool { (rootID?.number ?? 0) != (parentID?.number ?? 0) }
  enum CodingKeys: String, CodingKey {
    case rpid
    case author = "mid"
    case rootID = "root"
    case parentID = "parent"
    case member, content, like, action, rcount, ctime, reply_control
  }
  let member: Member?
  let content: Content
  let like: Int?
  let action: Int?
  let rcount: Int?
  let ctime: Double?
  var id: Int64 { rpid }
  typealias Member = ReplyAuthor
  struct Content: Decodable {
    struct Picture: Decodable {
      let img_src: String?
      let live_url: String?
      var img_width: Double? = nil
      var img_height: Double? = nil
    }
    let message: String
    let webLinks: [NSTextCheckingResult]
    let pictures: [Picture]?
    struct Jump: Decodable {
      let title: String?, extra: Extra?
      var app_url_schema: String? = nil
      struct Extra: Decodable {
        let goods_cm_control: ServiceID?, goods_item_id: ServiceID?, goods_prefetched_cache: String?
        let isWordSearch: Bool
        enum CodingKeys: String, CodingKey {
          case isWordSearch = "is_word_search"
          case goods_cm_control, goods_item_id, goods_prefetched_cache
        }
        init(goods: Bool, word: Bool) {
          isWordSearch = word
          goods_cm_control = goods ? ServiceID(1) : nil
          goods_item_id = nil
          goods_prefetched_cache = nil
        }
        init(from decoder: Decoder) throws {
          let c = try decoder.container(keyedBy: CodingKeys.self)
          isWordSearch =
            (try? c.decode(Bool.self, forKey: .isWordSearch))
            ?? ((try? c.decode(Int.self, forKey: .isWordSearch)) == 1)
          goods_cm_control = try? c.decode(ServiceID.self, forKey: .goods_cm_control)
          goods_item_id = (try? c.decodeIfPresent(ServiceID.self, forKey: .goods_item_id))?.number
            .map(ServiceID.init)
          goods_prefetched_cache =
            c.contains(.goods_prefetched_cache)
              && (try? c.decodeNil(forKey: .goods_prefetched_cache)) != true ? "" : nil
        }
      }
      var isGoods: Bool {
        extra?.goods_cm_control?.number == 1 || extra?.goods_item_id != nil
          || extra?.goods_prefetched_cache != nil
      }
    }
    let emote: [String: SiteEmote]?, at_name_to_mid: [String: Int64]?, jump_url: [String: Jump]?
    struct Ballot: Decodable { let id: ServiceID?, title: String? }
    let topics: Set<String>, vote: Ballot?
    init(_ p: ReplyGateway.Content) {
      topics = Set(p.topics.keys)
      vote = p.hasVote ? Ballot(id: ServiceID(p.vote.id), title: p.vote.title) : nil
      message = p.message
      webLinks = InlineDocument.detectWebLinks(in: p.message)
      pictures = p.pictures.map {
        Picture(img_src: $0.imgSrc, live_url: nil, img_width: $0.imgWidth, img_height: $0.imgHeight)
      }
      emote = p.emotes.mapValues {
        SiteEmote(
          text: $0.text, url: $0.url, meta: .init(size: Int($0.size), alias: nil),
          jump_url: $0.jumpURL, jump_title: $0.jumpTitle, webp_url: $0.webpURL, gif_url: $0.gifURL)
      }
      at_name_to_mid = p.atNameToMid
      jump_url = p.urls.mapValues { value in
        let x = value.extra
        return Jump(
          title: value.title,
          extra: .init(
            goods: value.hasExtra
              && (x.goodsCmControl == 1 || x.hasGoodsItemID || x.hasGoodsPrefetchedCache),
            word: x.isWordSearch), app_url_schema: value.appURLSchema)
      }
    }
    enum Keys: String, CodingKey {
      case message, pictures, emote, at_name_to_mid, jump_url, topics, vote
    }
    init(from decoder: Decoder) throws {
      let c = try decoder.container(keyedBy: Keys.self)
      struct TopicInfo: Decodable {}
      topics = Set(((try? c.decode([String: TopicInfo].self, forKey: .topics)) ?? [:]).keys)
      vote = try? c.decode(Ballot.self, forKey: .vote)
      message = try c.decode(String.self, forKey: .message)
      webLinks = InlineDocument.detectWebLinks(in: message)
      pictures = try? c.decode([Picture].self, forKey: .pictures)
      emote = try? c.decode([String: SiteEmote].self, forKey: .emote)
      at_name_to_mid = (try? c.decode([String: ServiceID].self, forKey: .at_name_to_mid))?
        .compactMapValues(\.number)
      jump_url = try? c.decode([String: Jump].self, forKey: .jump_url)
    }
  }
  struct Control: Decodable { let is_up_top: Bool? }
  let reply_control: Control?
  init(_ r: ReplyGateway.Row, includePreviews: Bool = false) {
    rpid = r.id
    author = ServiceID(r.mid)
    rootID = ServiceID(r.root)
    parentID = ServiceID(r.parent)
    member = ReplyAuthor(row: r)
    content = Content(r.content)
    like = Int(r.like)
    action = Int(r.replyControl.action)
    rcount = Int(r.count)
    ctime = Double(r.ctime)
    reply_control = .init(
      is_up_top: r.replyControl.isUpTop || r.replyControl.isAdminTop || r.replyControl.isVoteTop)
    authorPinned = r.replyControl.isUpTop
    otherPinned = r.replyControl.isAdminTop || r.replyControl.isVoteTop
    if r.replyControl.hasVoteOption {
      let o = r.replyControl.voteOption
      optionLabel =
        (o.labelKind == .red ? "红方" : o.labelKind == .blue ? "蓝方" : "投票") + "  " + o.desc
      optionID = o.voteID > 0 ? o.voteID : nil
    }
    cardLabels = r.replyControl.cardLabels.map(\.textContent).filter { !$0.isEmpty }
    dialogID = r.dialog > 0 ? r.dialog : nil
    initialTranslation = r.hasTranslatedContent ? Content(r.translatedContent) : nil
    translateEnabled =
      r.replyControl.translationSwitch == .showTranslation
      || r.replyControl.translationSwitch == .showOrigin || initialTranslation != nil
    showTranslation =
      r.replyControl.showTranslation || r.replyControl.translationSwitch == .showOrigin
    location = r.replyControl.location
    likedByOwner = r.replyControl.upLike
    repliedByOwner = r.replyControl.upReply
    if includePreviews { previews = r.replies.map { Reply($0) } }
  }
}
extension ReplyFilter {
  func accepts(_ r: Reply) -> Bool {
    let c = r.content
    return !hides(
      author: r.mid, body: c.message, mentions: Set(c.at_name_to_mid?.keys.map { $0 } ?? []),
      hasMedia: c.emote?.isEmpty == false || c.pictures?.isEmpty == false,
      hasGoods: c.jump_url?.values.contains { $0.isGoods } == true, nested: r.nested)
  }
}
extension BiliAPI {
  func replies(
    oid: Int64, type: Int, root: Int64?, sort: Int, cursor: String?, intro: String? = nil,
    expectedViewer: String? = nil
  ) async throws
    -> Page<Reply>
  {
    struct Result: Decodable {
      struct Cursor: Decodable {
        struct Pagination: Decodable { let next_offset: String? }
        let is_end: Bool?
        let pagination_reply: Pagination?
      }
      struct Count: Decodable { let count: Int? }
      struct Top: Decodable { let upper: Reply? }
      let replies: [Reply]?, top_replies: [Reply]?, top: Top?, root: Reply?
      let cursor: Cursor?
      let page: Count?
    }
    let filter = ReplyFilter(
      rules: .current(), blocked: RecommendationRules.current().blockedCreators,
      intro: root == nil ? intro : nil)
    func visible(_ page: Result) -> [Reply] {
      var all: [Reply] = []
      if root != nil, cursor == nil, let first = page.root { all.append(first) }
      if root == nil, cursor == nil {
        // Only the uploader's pinned reply, as in the original.
        if let upper = page.top?.upper { all.append(upper) }
      }
      all.append(contentsOf: page.replies ?? [])
      var seen = Set<Int64>()
      return all.filter { row in
        seen.insert(row.id).inserted && filter.accepts(row)
      }
    }
    if let root {
      let n = Int(cursor ?? "1") ?? 1
      let result = try await read(
        "/x/v2/reply/reply",
        ["oid": "\(oid)", "type": "\(type)", "root": "\(root)", "pn": "\(n)", "ps": "20"],
        expectedAccount: expectedViewer, as: Result.self)
      return .init(
        items: visible(result), next: n * 20 < (result.page?.count ?? 0) ? "\(n+1)" : nil)
    }
    if try await AccountJar.shared.current(.role(.heartbeat)) != nil {
      let n = Int(cursor ?? "1") ?? 1
      let r = try await read(
        "/x/v2/reply",
        [
          "oid": "\(oid)", "type": "\(type)", "sort": sort == 3 ? "1" : "0", "pn": "\(n)",
          "ps": "20",
        ], expectedAccount: expectedViewer, as: Result.self)
      return Page(items: visible(r), next: n * 20 < (r.page?.count ?? 0) ? "\(n+1)" : nil)
    }
    let pagination = String(
      decoding: try JSONEncoder().encode(["offset": cursor ?? ""]), as: UTF8.self)
    let result = try await read(
      "/x/v2/reply/main",
      ["oid": "\(oid)", "type": "\(type)", "mode": "\(sort)", "pagination_str": pagination],
      expectedAccount: expectedViewer, as: Result.self)
    let next = result.cursor?.pagination_reply?.next_offset
    return .init(
      items: visible(result),
      next: result.cursor?.is_end == true || next == cursor || next == "" ? nil : next)
  }
}

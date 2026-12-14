import AliothDesignSystem
import Foundation

/// 一次搜索读取的内核快照。
///
/// 只装 Sendable 的展示模型，跨 actor 边界安全；内核 `SearchHit` / `Video` /
/// `SharedLink` 一律在 `BiliAPI` 的 actor 隔离内完成映射。
struct SearchPageSnapshot: Sendable {
  let items: [SearchResultItem]
  let nextPage: Int?
  let total: Int?
}

/// 内核 `SearchHit` → 契约展示模型。
///
/// 视图层只认 `AliothDesignSystem` 里的类型；缺字段一律传 nil / 空串，
/// **不编造**（搜索卡片没有 UP 头像，`SearchHit.video` 也没有 `cid`）。
enum SearchMapper {
  // MARK: - 域与筛选

  static func domain(_ scope: SearchScope) -> SearchDomain {
    switch scope {
    case .mixed: return .mixed
    case .video: return .video
    case .bangumi: return .bangumi
    case .cinema: return .cinema
    case .live: return .live
    case .creator: return .creator
    case .article: return .article
    }
  }

  /// 筛选 → 内核白名单字段。
  ///
  /// 内核只认 `order` / `duration` / `tids` / `pubtime_begin_s` / `pubtime_end_s` /
  /// `order_sort` / `user_type` / `category_id`，其它键静默丢弃（`UnifiedSearch.swift`）。
  /// 只有综合 / 视频域带筛选：用户与专栏各有自己的排序参数，这里不混用。
  static func fields(_ filters: SearchFilters, scope: SearchScope) -> [String: String] {
    guard scope == .mixed || scope == .video else { return [:] }
    var fields = ["duration": String(filters.duration.rawValue)]
    if filters.order != .totalrank { fields["order"] = filters.order.rawValue }
    return fields
  }

  // MARK: - 命中映射

  static func item(_ hit: SearchHit) -> SearchResultItem? {
    switch hit.content {
    case .video(let video):
      return .video(id: hit.id, card: VideoCardMapper.map(video))
    case .person(let person):
      return .person(
        SearchPersonModel(
          mid: person.creator.mid,
          name: person.creator.uname ?? "",
          avatarURL: person.creator.face.flatMap(httpsURL),
          meta: person.meta,
          liveRoomID: person.room,
          uploads: person.uploads.map(VideoCardMapper.map)))
    case .link(let link, let card):
      return .link(
        SearchLinkModel(
          id: hit.id,
          kind: kind(of: link),
          title: card.title,
          coverURL: card.cover.flatMap(httpsURL),
          description: card.description))
    case .external(let url, let card):
      return .link(
        SearchLinkModel(
          id: hit.id,
          kind: .web(url),
          title: card.title,
          coverURL: card.cover.flatMap(httpsURL),
          description: card.description))
    }
  }

  /// 复合链接（带时间点 / 评论 / 分 P）取最内层可导航目标；
  /// 没有路由的课程、赛事、剧集等标成 `.unsupported`。
  private static func kind(of link: SharedLink) -> SearchLinkKind {
    switch link {
    case .season(let id):
      return .season(id)
    case .subscriptionSeason(let id):
      return .season(id)
    case .room(let id):
      return .room(id)
    case .creator(let id):
      return .creator(id)
    case .article(let id):
      return .article(id)
    case .video(let bvid, let cid):
      // `SharedLink` 的 cid 是内核宽松解出来的 Int?；路由要求 Int64?。
      return .video(bvid: bvid, cid: cid.map(Int64.init))
    case .archive(let aid, let cid):
      // `.archive` 只有 aid：用内核同一套 AV→BV 算法换出 BV 号再进详情。
      if let bvid = ArchiveNumber.bv(aid) {
        return .video(bvid: bvid, cid: cid.map(Int64.init))
      }
      return .unsupported
    case .browser(let url):
      return .web(url)
    case .positioned(let page, _):
      return kind(of: page)
    case .archivePart(let page, let cid):
      // 分 P 链接：内层给出 bvid 时把分 P cid 一起带进详情。
      if case .video(let bvid, _) = kind(of: page) {
        return .video(bvid: bvid, cid: cid)
      }
      return kind(of: page)
    case .commentOn(let page, _, _):
      return kind(of: page)
    default:
      return .unsupported
    }
  }
}

// MARK: - 内核扩展（映射留在 actor 内）

extension BiliAPI {
  /// 分页搜索，并在 actor 内把命中映射成展示模型。
  func searchPageSnapshot(
    term: String, domain: SearchDomain, page: Int, fields: [String: String], owner: String?
  ) async throws -> SearchPageSnapshot {
    let result = try await searchPage(
      term, domain: domain, page: page, fields: fields, owner: owner)
    return SearchPageSnapshot(
      items: result.items.compactMap(SearchMapper.item),
      nextPage: result.next.flatMap(Int.init),
      total: result.reportedTotal)
  }

  /// 热搜榜：`list` 与 `top_list` 合并、按 keyword 去重，最多 `limit` 条。
  func searchTrendList(limit: Int, owner: String?) async throws -> [SearchTrend] {
    let sheet = try await trends(limit: limit, owner: owner)
    var seen = Set<String>()
    var items: [SearchTrend] = []
    for trend in (sheet.list ?? []) + (sheet.top_list ?? []) {
      let keyword = trend.keyword.trimmingCharacters(in: .whitespacesAndNewlines)
      guard !keyword.isEmpty, seen.insert(keyword).inserted else { continue }
      items.append(SearchTrend(keyword: keyword, title: trend.title))
      if items.count >= limit { break }
    }
    return items
  }

  /// 默认搜索词：空串按「没有」处理，避免空态出现空胶囊。
  func searchDefaultWordText(owner: String) async -> String? {
    let word = try? await searchDefaultWord(owner: owner)
    let trimmed = word?.trimmingCharacters(in: .whitespacesAndNewlines)
    return (trimmed?.isEmpty == false) ? trimmed : nil
  }
}

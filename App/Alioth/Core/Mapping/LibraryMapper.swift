import AliothDesignSystem
import Foundation

/// 内核媒体库模型 → 展示模型。
///
/// 约定：
/// 1. 只映射 App 已有目的地的条目；内核给出音频、课程、番剧单集等没有对应路由的
///    目标时落到 `.unavailable`，由列表显示灰态，**不猜一个近似页面**。
/// 2. 内核已经是计算好的文案（`caption` / `displayName` / `badge`）直接沿用，
///    不在 App 层重新拼一套。
/// 3. 映射函数在 `BiliAPI` actor 隔离内调用，跨边界返回的是 Sendable 的展示模型。
enum LibraryMapper {
  // MARK: - 四个 shelf 入口

  static func row(_ item: ProfileShelfItem) -> LibraryRowModel {
    let target = target(item.target)
    return LibraryRowModel(
      id: item.id,
      title: item.title,
      subtitle: item.caption,
      coverURL: item.cover,
      // 内核进度是 0…1；越界值夹到区间内，避免进度条画到外面。
      progress: item.progress.map { min(max($0, 0), 1) },
      badge: target.isUnavailable ? String(localized: "不可用") : nil,
      target: target
    )
  }

  /// 关注的 UP 主。
  static func row(_ creator: Creator) -> LibraryRowModel {
    let name = creator.uname?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
    let sign = creator.sign?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
    return LibraryRowModel(
      id: "creator:\(creator.mid)",
      title: name.isEmpty ? String(localized: "UP 主") : name,
      subtitle: sign.isEmpty ? nil : sign,
      coverURL: creator.face.flatMap(httpsURL),
      progress: nil,
      badge: nil,
      target: creator.mid > 0 ? .creator(mid: creator.mid) : .unavailable
    )
  }

  // MARK: - 收藏夹内页

  static func row(_ item: FavoriteMedia) -> LibraryRowModel {
    let target = target(item)
    let upper = item.upper?.name?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
    // 失效条目标题由内核 `displayName` 给出；这里只补状态标签，不重复判断原因。
    let badge: String?
    if item.unavailable {
      badge = String(localized: "已失效")
    } else if target.isUnavailable {
      badge = String(localized: "暂不支持")
    } else {
      badge = nil
    }
    return LibraryRowModel(
      id: item.id,
      title: item.displayName,
      subtitle: upper.isEmpty ? nil : upper,
      coverURL: item.cover.flatMap(httpsURL),
      progress: nil,
      badge: badge,
      target: target
    )
  }

  // MARK: - 目标映射

  private static func target(_ target: ProfileShelfItem.Target) -> LibraryTarget {
    switch target {
    case .link(let link):
      return Self.target(link)
    case .folder(let id):
      return id > 0 ? .folder(id: id) : .unavailable
    case .season(let id):
      return id > 0 ? .season(id: id) : .unavailable
    case .courseHistory:
      // 课程历史没有对应页面（Route 里没有课程详情）。
      return .unavailable
    case .unavailable:
      return .unavailable
    }
  }

  private static func target(_ item: FavoriteMedia) -> LibraryTarget {
    guard !item.unavailable else { return .unavailable }
    switch item.type {
    case 24:
      return item.number > 0 ? .season(id: item.number) : .unavailable
    case 12:
      // 音频收藏没有播放页。
      return .unavailable
    default:
      if let raw = item.bvid ?? item.bv_id, let bvid = canonicalBVID(raw) {
        return .video(bvid: bvid, cid: nil)
      }
      if item.type == 2, let bvid = ArchiveNumber.bv(item.number) {
        return .video(bvid: bvid, cid: nil)
      }
      return .unavailable
    }
  }

  private static func target(_ link: SharedLink) -> LibraryTarget {
    switch link {
    case .video(let bvid, _):
      return canonicalBVID(bvid).map { .video(bvid: $0, cid: nil) } ?? .unavailable
    case .archive(let aid, _):
      // 只有 aid 时用编号换算拿 BV 号，换算失败就按不可用处理。
      return ArchiveNumber.bv(aid).map { .video(bvid: $0, cid: nil) } ?? .unavailable
    case .archivePart(let inner, let cid):
      if case .video(let bvid, _) = inner, let bvid = canonicalBVID(bvid) {
        return .video(bvid: bvid, cid: cid)
      }
      return Self.target(inner)
    case .positioned(let inner, _):
      // 续播位置需要播放器支持，路由只能带 bvid/cid；进度由行内进度条展示。
      return Self.target(inner)
    case .season(let id), .subscriptionSeason(let id):
      return id > 0 ? .season(id: id) : .unavailable
    case .favoriteFolder(let id):
      return id > 0 ? .folder(id: id) : .unavailable
    case .creator(let mid):
      return mid > 0 ? .creator(mid: mid) : .unavailable
    case .room(let id):
      return id > 0 ? .live(roomID: id) : .unavailable
    default:
      // 番剧单集、课程、音频、文章、动态等暂时没有对应页面。
      return .unavailable
    }
  }

  /// 只接受内核能反解回 aid 的规范 BV 号，避免把原始 URI 当成视频 id。
  private static func canonicalBVID(_ raw: String) -> String? {
    let value = raw.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !value.isEmpty, ArchiveNumber.av(value) != nil else { return nil }
    return value
  }
}

import AliothDesignSystem
import Foundation

/// 内核浏览模型 → 设计系统展示模型。
///
/// 只在 App 模块内使用；设计系统不引用内核类型，因此 `#Preview` 可以完全脱离内核。
enum BrowseMapper {
  // MARK: - 分区

  /// 内核静态分区表（22 项，含 `全部分区`）。
  ///
  /// 内核没有服务端分区树接口，这里**原样**使用 `VideoSearchOptions.zones` 的
  /// `(tid, 名称)`，不新增、不重排。
  static var partitions: [PartitionModel] {
    VideoSearchOptions.zones.map { zone in
      PartitionModel(id: Int64(zone.0), title: zone.1, systemImage: symbol(for: zone.1))
    }
  }

  /// 分区图标。只影响观感，服务端没有对应字段。
  private static func symbol(for title: String) -> String {
    switch title {
    case "全部分区": return "square.grid.2x2"
    case "动画": return "sparkles.tv"
    case "番剧": return "tv"
    case "国创": return "paintpalette"
    case "音乐": return "music.note"
    case "舞蹈": return "figure.dance"
    case "游戏": return "gamecontroller"
    case "知识": return "book"
    case "科技": return "cpu"
    case "运动": return "figure.run"
    case "汽车": return "car"
    case "生活": return "house"
    case "美食": return "fork.knife"
    case "动物": return "pawprint"
    case "鬼畜": return "repeat"
    case "时尚": return "tshirt"
    case "资讯": return "newspaper"
    case "娱乐": return "theatermasks"
    case "影视": return "film"
    case "纪录片": return "camera"
    case "电影": return "popcorn"
    case "电视": return "rectangle.on.rectangle"
    default: return "square.grid.2x2"
    }
  }

  // MARK: - 番剧 / 影视索引

  /// 内核 `Season` → 索引卡片。
  static func seasonCard(_ season: Season) -> SeasonCardModel {
    SeasonCardModel(
      id: season.season_id,
      title: season.title,
      // `cover` 是非可选 String，空串时 `httpsURL` 返回 nil。
      coverURL: httpsURL(season.cover),
      subtitle: season.watchLabel,
      badge: season.badge,
      labels: season.cardLabels
    )
  }

  // MARK: - 番剧 / 影视详情

  /// 内核 `SeasonInfo` → 详情展示模型。
  ///
  /// - Parameter isFollowed: 追番状态。登录后由适配层单独读 `seasonFollowStatus`；
  ///   游客传 nil，**不要用 `false` 冒充未追番**。
  static func seasonDetail(_ info: SeasonInfo, requestedID: Int64, isFollowed: Bool?) -> SeasonDetailModel {
    SeasonDetailModel(
      id: info.season_id ?? requestedID,
      title: info.title,
      subtitle: info.season_title,
      coverURL: info.cover.flatMap(httpsURL),
      summary: info.evaluate,
      rating: info.rating.flatMap { rating in
        rating.score.map { SeasonRatingModel(score: $0, count: rating.count) }
      },
      styles: info.styles ?? [],
      areas: (info.areas ?? []).compactMap(\.name),
      badge: info.badge,
      views: info.stat?.views,
      groups: info.groups.map { group in
        SeasonGroupModel(
          id: group.id,
          title: group.title,
          episodes: group.episodes.map(episode)
        )
      },
      restriction: info.viewingRestriction,
      isFollowed: isFollowed ?? info.user_status?.favored.map { $0 != 0 }
    )
  }

  /// 内核 `SeasonInfo.Episode` → 选集条目。
  ///
  /// 可播判定直接用内核派生属性 `catalogPlayable`（含 `canResolveCID` 分支），
  /// 不在 App 层重算版权 / 地区 / 会员状态。
  static func episode(_ episode: SeasonInfo.Episode) -> SeasonEpisodeModel {
    SeasonEpisodeModel(
      id: episode.id,
      title: episode.label,
      badge: episode.badge,
      coverURL: episode.cover.flatMap(httpsURL),
      // PGC 单集接口的 duration 是毫秒（与稿件 Video.duration 的秒不同）。
      duration: episode.duration.map { TimeInterval($0) / 1000 },
      isPlayable: episode.catalogPlayable,
      accessReason: episode.accessReason
    )
  }
}

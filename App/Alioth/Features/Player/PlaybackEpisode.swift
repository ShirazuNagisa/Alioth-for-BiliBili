import Foundation

/// 番剧 / 影视 / 课程的一集播放条目。
///
/// App target 与内核同模块，因此这里直接携带内核 `SeasonInfo.Episode`；
/// 该类型不会出现在 `AliothDesignSystem` 的契约里。
struct PlaybackEpisode: Identifiable {
  let episode: SeasonInfo.Episode
  /// 所属季 ID；锁屏/历史记录需要。
  let seasonID: Int64?
  /// 内核 `season_type`（1 番剧、4 国创、2 电影……）。
  let seasonType: Int?
  /// 季标题，用作锁屏副标题和播放页标题。
  let seasonTitle: String?

  var id: Int64 { episode.id }
  var title: String { episode.label }
  var coverURL: URL? { episode.cover.flatMap(httpsURL) }

  init(
    episode: SeasonInfo.Episode, seasonID: Int64? = nil, seasonType: Int? = nil,
    seasonTitle: String? = nil
  ) {
    self.episode = episode
    self.seasonID = seasonID
    self.seasonType = seasonType
    self.seasonTitle = seasonTitle
  }
}

/// 番剧取流能力。由 App 层的 `PlaybackServiceAdapter` 实现；
/// `PlaybackSession` 通过 `as?` 使用，避免把内核类型带进 DesignSystem 契约。
@MainActor
protocol EpisodePlaybackService: AnyObject {
  func loadEpisode(_ episode: PlaybackEpisode) async
}

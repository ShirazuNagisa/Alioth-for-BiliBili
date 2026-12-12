// Split from LiLite Sources/PiliNative/Discover/Seasons.swift lines 4-27: BiliAPI seasons/seasonInfo/episodeFormats services; SeasonView/EpisodePlayer views stay in the app layer.
import Foundation

extension BiliAPI {
  func seasons(_ category: Int, page: Int, order: Int) async throws -> Page<Season> {
    struct Result: Decodable {
      let list: [Season]?
      let total: Int?
    }
    let r = try await read(
      "/pgc/season/index/result",
      [
        "season_type": "\(category)", "page": "\(page)", "pagesize": "20", "type": "1",
        "order": "\(order)", "sort": "0",
      ], as: Result.self)
    return .init(items: r.list ?? [], next: page * 20 < (r.total ?? 0) ? "\(page+1)" : nil)
  }
  func seasonInfo(_ id: Int64, expectedAccount: String? = nil) async throws -> SeasonInfo {
    try await read("/pgc/view/web/season", ["season_id": "\(id)"], expectedAccount: expectedAccount, as: SeasonInfo.self)
  }
  func episodeFormats(
    _ episode: SeasonInfo.Episode, language: String? = nil, expectedAccount: String? = nil
  ) async throws -> (DashFormats, [EpisodeClip]) {
    try await playEpisodeService(episode,course:false,language:language,expectedAccount:expectedAccount)

  }
}

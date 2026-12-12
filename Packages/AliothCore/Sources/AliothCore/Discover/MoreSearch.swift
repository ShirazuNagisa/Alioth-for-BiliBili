// Split from LiLite Sources/PiliNative/Discover/MoreSearch.swift lines 3-16: BiliAPI.Trend/TrendSheet/trends only; TrendLabel and TrendingSearchPage views stay in the app layer.
import Foundation
extension BiliAPI {
  struct Trend: Decodable, Identifiable {
    let keyword: String
    let show_name: String?, icon: String?, show_live_icon: Bool?, recommend_reason: String?
    var id: String { keyword }
    var title: String { show_name ?? keyword }
  }
  struct TrendSheet: Decodable { let list: [Trend]?, top_list: [Trend]? }
  func trends(limit: Int = 10, owner: String?) async throws -> TrendSheet {
    try await read(
      "/x/v2/search/trending/ranking", ["limit": String(limit)], expectedAccount: owner,
      as: TrendSheet.self)
  }
}

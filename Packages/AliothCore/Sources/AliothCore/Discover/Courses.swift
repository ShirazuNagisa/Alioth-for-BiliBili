// Split from LiLite Sources/PiliNative/Discover/Courses.swift lines 364-420: BiliAPI course services; CoursesView/CourseDetail views stay in the app layer.
import Foundation

extension BiliAPI {
  func courseCatalog(_ id: Int64, byEpisode: Bool, videoOwner: String) async throws -> CourseCatalog
  {
    guard id > 0 else { throw ServiceError("课程编号无效") }
    struct Envelope: Decodable { let code: Int, message: String?, data: CourseCatalog? }
    func query(_ path: String) async throws -> CourseCatalog {
      let raw = try await fetch(
        path, [byEpisode ? "ep_id" : "season_id": String(id)], host: "api.bilibili.com",
        expectedAccount: videoOwner, cacheVideoIdentity: true)
      let r = try JSONDecoder().decode(Envelope.self, from: raw)
      guard r.code == 0, let c = r.data, c.season_id > 0, byEpisode || c.season_id == id else {
        throw ServiceError(r.message ?? "课程暂不可用")
      }
      return c
    }
    let basic = try await query("/pugv/view/web/season")
    var complete = try await query("/pugv/view/web/season/v2")
    guard complete.season_id == basic.season_id else { throw ServiceError("课程目录不匹配") }
    if complete.sections == nil && complete.episodes == nil { throw ServiceError("未能读取课程目录") }
    if complete.sections != nil { complete.episodes = basic.episodes }
    return complete
  }
  // When main and playback accounts differ, never use the playback account's favorite state for a main-account mutation.
  func courseFavoriteState(_ id: Int64, owner: String) async throws -> Int? {
    guard id > 0, !owner.isEmpty,
      let url = URL(string: "https://api.bilibili.com/pugv/view/web/season?season_id=" + String(id))
    else { throw URLError(.badURL) }
    return try await ConnectionRetry.current().perform(readOnly: true) { _ in
      guard let account = try await AccountJar.shared.current(.role(.main)), account.id == owner
      else { throw ServiceError("账号已切换") }
      var req = URLRequest(url: url)
      req.httpShouldHandleCookies = false
      req.setValue(account.header, forHTTPHeaderField: "Cookie")
      req.setValue("https://www.bilibili.com/", forHTTPHeaderField: "Referer")
      let (data, raw) = try await self.webResponse(req, identity: account)
      struct Status: Decodable {
        struct Value: Decodable { let user_status: SeasonInfo.User? }
        let code: Int, data: Value?
      }
      guard (raw as? HTTPURLResponse)?.statusCode == 200,
        let r = try? JSONDecoder().decode(Status.self, from: data), r.code == 0
      else { throw ServiceError("未能读取课程收藏状态") }
      return r.data?.user_status?.favored
    }
  }
}
extension BiliAPI {
  func courseFormats(
    _ e: SeasonInfo.Episode, language: String? = nil, expectedAccount: String? = nil
  ) async throws -> DashFormats {
    try await playEpisodeService(
      e, course: true, language: language, expectedAccount: expectedAccount
    ).0

  }
}

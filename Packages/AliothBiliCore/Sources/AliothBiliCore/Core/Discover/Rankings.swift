// Split from LiLite Sources/PiliNative/Discover/Rankings.swift lines 3-20: CuratedEdition model and BiliAPI.curatedEdition; Rankings view stays in the app layer.
import Foundation
struct CuratedEdition: Decodable {
  struct Info: Decodable { let name: String?, label: String?, media_id: Int64? }
  let list: [Video]?, config: Info?, reminder: String?, media_id: Int64?
}
extension BiliAPI {
  func curatedEdition(_ number: Int?, page: Int, owner: String) async throws -> CuratedEdition {
    if let number {
      return try await read(
        "/x/web-interface/popular/series/one",
        try await sign(["number": String(number), "web_location": "333.934"]),
        expectedAccount: owner, as: CuratedEdition.self)
    }
    return try await read(
      "/x/web-interface/popular/precious",
      try await sign(["page": String(page), "page_size": "100", "web_location": "333.934"]),
      expectedAccount: owner, as: CuratedEdition.self)
  }
}

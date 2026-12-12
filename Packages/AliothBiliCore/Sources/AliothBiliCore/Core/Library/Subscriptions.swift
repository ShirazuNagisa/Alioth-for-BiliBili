// Split from LiLite Sources/PiliNative/Library/Subscriptions.swift lines 3-14: Subscription model only; subscription views stay in the app layer.
import Foundation

struct Subscription: Decodable, Identifiable {
  struct Owner: Decodable { let mid: Int64?, name: String? }
  struct Count: Decodable { let play: Int64? }
  let id: Int64
  var type: Int? = nil, title: String? = nil, intro: String? = nil, media_count: Int? = nil
  var cover: String? = nil, state: Int? = nil, upper: Owner? = nil, view_count: Int64? = nil,
    cnt_info: Count? = nil
  var kind: String { type == 11 ? "收藏夹" : type == 21 ? "合集" : "订阅" }
  var name: String { title ?? kind }
  var picture: URL? { cover.flatMap(GalleryPicture.source) }
  var count: Int64? { view_count ?? cnt_info?.play }
}

// Split from LiLite Sources/PiliNative/Social/FeedDirectory.swift lines 3-42: DynamicPortal models only; CommunityFilterPanel view stays in the app layer.
import Foundation

struct DynamicPortal: Decodable {
  struct Person: Decodable, Identifiable {
    let mid: Int64, uname: String?, face: String?
    var has_update: Bool?
    init(mid: Int64, uname: String?, face: String? = nil) {
      self.mid = mid
      self.uname = uname
      self.face = face
    }
    var id: Int64 { mid }
    enum Keys: String, CodingKey { case mid, uname, face, has_update }
    init(from decoder: Decoder) throws {
      let c = try decoder.container(keyedBy: Keys.self)
      mid = try c.decode(ServiceID.self, forKey: .mid).number ?? 0
      face = try c.decodeIfPresent(String.self, forKey: .face)
      uname = try c.decodeIfPresent(String.self, forKey: .uname)
      has_update =
        (try? c.decode(Bool.self, forKey: .has_update))
        ?? (try? c.decode(Int.self, forKey: .has_update)).map { $0 != 0 }
    }
  }
  struct Live: Decodable {
    struct Room: Decodable, Identifiable {
      let mid: Int64?, uname: String?, title: String?, face: String?, room_id: Int64?
      var id: Int64 { room_id ?? mid ?? 0 }
      enum Keys: String, CodingKey { case mid, uname, title, face, room_id }
      init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: Keys.self)
        mid = try? c.decode(ServiceID.self, forKey: .mid).number
        room_id = try? c.decode(ServiceID.self, forKey: .room_id).number
        uname = try c.decodeIfPresent(String.self, forKey: .uname)
        title = try c.decodeIfPresent(String.self, forKey: .title)
        face = try? c.decode(String.self, forKey: .face)
      }
    }
    let count: ServiceID?, items: [Room]?
  }
  struct Users: Decodable { let items: [Person]?, has_more: Bool?, offset: String? }
  let up_list: Users?, live_users: Live?
}

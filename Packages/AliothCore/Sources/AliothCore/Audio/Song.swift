// Split from LiLite Sources/PiliNative/Audio/Song.swift lines 3-15: AudioSong model and BiliAPI song service; SongView stays in the app layer.
import Foundation

struct AudioSong: Decodable {
  var uid: Int64? = nil
  let id: Int64, title: String, author: String?, cover: String?, intro: String?, lyric: String?,
    duration: Int?, bvid: String?
}
extension BiliAPI {
  func song(_ id: Int64) async throws -> AudioSong {
    try await read(
      "/audio/music-service-c/web/song/info", ["sid": "\(id)"], host: "www.bilibili.com",
      as: AudioSong.self)
  }

}

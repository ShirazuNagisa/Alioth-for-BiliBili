// Split from LiLite Sources/PiliNative/Library/FolderCover.swift lines 1-45 (FolderCoverPicker stays in the UI layer).
import Foundation
extension BiliAPI {
  func folderCover(_ jpeg: Data, uid: String) async throws -> String {
    guard !jpeg.isEmpty, jpeg.count <= 8 * 1024 * 1024,
      let owner = try await AccountJar.shared.current(),
      owner.id == uid, let csrf = owner.csrf
    else { throw ServiceError("无法上传收藏夹封面") }
    let boundary = "Pili-" + UUID().uuidString
    var data = Data()
    func append(_ s: String) { data.append(contentsOf: s.utf8) }
    for (name, value) in [("bucket", "medialist"), ("dir", "cover"), ("csrf", csrf)] {
      append(
        "--\(boundary)\r\nContent-Disposition: form-data; name=\"\(name)\"\r\n\r\n\(value)\r\n")
    }
    append(
      "--\(boundary)\r\nContent-Disposition: form-data; name=\"file\"; filename=\"cover.jpg\"\r\nContent-Type: image/jpeg\r\n\r\n"
    )
    data.append(jpeg)
    append("\r\n--\(boundary)--\r\n")
    var req = URLRequest(
      url: URL(string: "https://api.bilibili.com/x/upload/web/image")!, timeoutInterval: 30)
    req.httpMethod = "POST"
    req.httpBody = data
    req.httpShouldHandleCookies = false
    req.setValue(owner.header, forHTTPHeaderField: "Cookie")
    req.setValue("https://www.bilibili.com/", forHTTPHeaderField: "Referer")
    req.setValue("multipart/form-data; boundary=" + boundary, forHTTPHeaderField: "Content-Type")
    struct Result: Decodable {
      struct Image: Decodable { let location: String? }
      let code: Int, message: String?, data: Image?
    }
    let (bytes, raw) = try await webResponse(req, identity: owner)
    guard (raw as? HTTPURLResponse)?.statusCode == 200 else { throw ServiceError("封面上传失败") }
    let reply = try JSONDecoder().decode(Result.self, from: bytes)
    guard reply.code == 0, let source = reply.data?.location,
      let url = GalleryPicture.source(source)
    else {
      throw ServiceError(reply.message ?? "未收到封面地址")
    }
    return url.absoluteString
  }
}

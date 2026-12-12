// Split from LiLite Sources/PiliNative/Social/Compose.swift lines 4-86: BiliAPI.upload extension only; DynamicComposer views stay in the app layer.
import Foundation

extension BiliAPI {
  struct Uploaded: Decodable {
    let image_url: String
    let image_width: Int
    let image_height: Int
    let img_size: Double?
  }
  func upload(
    _ data: Data, account: Identity, biz: String = "new_dyn", format: IMImageFormat = .jpeg
  ) async throws -> Uploaded {
    guard let csrf = account.csrf else { throw ServiceError("登录状态已失效") }
    let boundary = "PiliNative-" + UUID().uuidString
    var body = Data()
    for (k, v) in [("category", "daily"), ("biz", biz), ("csrf", csrf)] {
      body.append(
        Data("--\(boundary)\r\nContent-Disposition: form-data; name=\"\(k)\"\r\n\r\n\(v)\r\n".utf8))
    }
    body.append(
      Data(
        "--\(boundary)\r\nContent-Disposition: form-data; name=\"file_up\"; filename=\"photo.\(format.ext)\"\r\nContent-Type: \(format.mime)\r\n\r\n"
          .utf8))
    body.append(data)
    body.append(Data("\r\n--\(boundary)--\r\n".utf8))
    var r = URLRequest(
      url: URL(string: "https://api.bilibili.com/x/dynamic/feed/draw/upload_bfs")!,
      timeoutInterval: 60)
    r.httpMethod = "POST"
    r.httpBody = body
    r.setValue(account.header, forHTTPHeaderField: "Cookie")
    r.setValue("multipart/form-data; boundary=\(boundary)", forHTTPHeaderField: "Content-Type")
    r.setValue("https://t.bilibili.com/", forHTTPHeaderField: "Referer")
    try Task.checkCancellation()
    guard try await AccountJar.shared.current()?.id == account.id else {
      throw ServiceError("账号已切换")
    }
    let (bytes, h) = try await webResponse(r, identity: account)
    struct R: Decodable {
      let code: Int
      let message: String?
      let data: Uploaded?
    }
    let v = try JSONDecoder().decode(R.self, from: bytes)
    guard (h as? HTTPURLResponse)?.statusCode == 200, v.code == 0, let image = v.data else {
      throw ServiceError(v.message ?? "图片上传失败")
    }
    return image
  }

  func publish(
    _ draft: DynamicDraftFile, scope: DynamicDraftScope, repost: String?,
    resource: DynamicShareResource?, suffix: [ReplyDraft.Piece] = []
  ) async throws -> String? {
    try draft.check(scope)
    guard let account = try await AccountJar.shared.current(), account.id == scope.owner else {
      throw ServiceError("账号已切换")
    }
    guard DynamicDraftScope(owner: scope.owner, repost: repost, resource: resource) == scope,
      draft.title.count <= 20
    else { throw ServiceError("草稿标题或目标无效") }
    if let date = draft.scheduled, draft.privateOnly || !DynamicDraftFile.scheduling(date) {
      throw ServiceError("定时发布请选择六分钟后至七天内的公开时间")
    }
    let disk = DynamicDraftDisk.app
    var pics: [[String: Any]] = []
    for id in draft.pictures {
      try Task.checkCancellation()
      let raw = try Data(contentsOf: disk.image(id, scope: scope), options: .mappedIfSafe)
      let p = try await upload(raw, account: account)
      pics.append([
        "img_src": p.image_url, "img_width": p.image_width, "img_height": p.image_height,
        "img_size": p.img_size ?? Double(raw.count) / 1024,
      ])
    }
    let uploadID =
      "\(resource != nil ? "0" : scope.owner)_\(Int(Date().timeIntervalSince1970))_\(Int.random(in:1000...9999))"
    let body = try DynamicPublishWire.body(
      draft: draft, scope: scope, repost: repost, resource: resource, pictures: pics,
      suffix: suffix, uploadID: uploadID)
    try Task.checkCancellation()
    let value = try await dynPost("/x/dynamic/feed/create/dyn", body, expectedAccount: scope.owner)
    return DynamicPublishWire.receiptID(value)
  }
}

import Foundation

// Kernel addition (missing-capabilities §2.6), modeled on upstream
// Library/FolderEditor.swift:76,103 and FavoriteFolderScreen.swift:110,212.

/// Editable folder metadata (`/x/v3/fav/folder/info` payload).
struct FolderInfo: Decodable {
  let title: String?, intro: String?, cover: String?, attr: Int?
  var isDefault: Bool { attr.map { ($0 & 2) == 0 } ?? false }
  var isHidden: Bool { ((attr ?? 0) & 1) == 1 }
}

extension BiliAPI {
  func folderInfo(id: Int64, owner: String) async throws -> FolderInfo {
    try await read(
      "/x/v3/fav/folder/info", ["media_id": String(id)],
      expectedAccount: owner, as: FolderInfo.self)
  }

  /// Create a folder. Returns the new folder id when the server echoes one.
  func createFolder(title: String, intro: String, privacy: Bool, cover: String, owner: String) async throws -> Int64? {
    let data = try await submitResponse(
      "/x/v3/fav/folder/add",
      ["title": title, "intro": intro, "privacy": privacy ? "1" : "0", "cover": cover],
      expectedAccount: owner)
    struct Result: Decodable { let id: Int64? }
    return (try? JSONDecoder().decode(Result.self, from: data))?.id
  }

  func editFolder(id: Int64, title: String, intro: String, privacy: Bool, cover: String, owner: String) async throws {
    try await submit(
      "/x/v3/fav/folder/edit",
      ["title": title, "intro": intro, "privacy": privacy ? "1" : "0", "cover": cover, "media_id": String(id)],
      expectedAccount: owner)
  }

  func deleteFolders(ids: [Int64], owner: String) async throws {
    try await submit(
      "/x/v3/fav/folder/del",
      ["media_ids": ids.map(String.init).joined(separator: ","), "platform": "web"],
      expectedAccount: owner)
  }
}

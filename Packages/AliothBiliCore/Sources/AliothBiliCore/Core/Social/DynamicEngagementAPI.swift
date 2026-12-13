import AliothWire
import Foundation

// Kernel additions for social inventory gaps, modeled on upstream
// Social/EmoteInput.swift:100 (emote panel), Social/CreatorSpace.swift:864
// (space record) and Social/IMSessions.swift:267 (read-all).
// Dynamic like/repost lists ride the Wire DynamicGateway (mobileCall transport).

/// One emoticon package (`/x/emote/user/panel/web` payload item).
struct EmotePackage: Decodable {
  let id: Int?, text: String?, type: Int?, url: String?, emote: [SiteEmote]?
}

/// Comment sort order (kernel replies(sort:) raw values).
enum ReplySort: Int {
  case time = 2, hot = 3
}

extension BiliAPI {
  /// People who liked a dynamic (gateway-backed, cursor paging).
  func dynamicLikes(_ id: String, cursor: String? = nil, owner: String?) async throws -> Page<DynamicGateway.Person> {
    let page = try await socialService(for: owner).likes(id, cursor: cursor)
    return .init(items: page.rows, next: page.next)
  }

  /// Reposts of a dynamic (gateway-backed, cursor paging).
  func dynamicReposts(_ id: String, cursor: String? = nil, owner: String?) async throws -> Page<DynamicGateway.Repost> {
    let page = try await socialService(for: owner).reposts(id, cursor: cursor)
    return .init(items: page.rows, next: page.next)
  }

  /// Full creator space record (sections/relations/reservations).
  func creatorSpace(mid: Int64, owner: String?) async throws -> CreatorSpaceRecord {
    try await read(
      "/x/v2/space", CreatorSpaceRequest.fields(mid),
      host: "app.bilibili.com", expectedAccount: owner ?? "", as: CreatorSpaceRecord.self)
  }

  /// Reply emoticon packages for the composer.
  func emotePackages(owner: String?) async throws -> [EmotePackage] {
    struct Response: Decodable { let packages: [EmotePackage]? }
    let r = try await read(
      "/x/emote/user/panel/web", ["business": "reply", "web_location": "333.1245"],
      expectedAccount: owner, as: Response.self)
    return (r.packages ?? []).filter { !($0.emote ?? []).isEmpty }
  }

  /// Clear unread for one IM session category (upstream read-all action).
  func clearIMUnread(_ type: PiliIM_SessionPageType, owner: String) async throws {
    try await instantMessaging(for: owner).clearUnread(type)
  }

  /// Clear unread across the main IM categories.
  func markAllIMRead(owner: String) async throws {
    let gateway = instantMessaging(for: owner)
    for type in [PiliIM_SessionPageType.home, .unfollowed, .stranger, .group] {
      try await gateway.clearUnread(type)
    }
  }
}

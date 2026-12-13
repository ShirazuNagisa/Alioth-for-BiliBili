import Foundation

// Kernel addition (missing-capabilities §2.7/§2.8), modeled on upstream
// Library/HistoryLibrary.swift:165,181,221 and Library/CloudLibrarySource.swift:101-103.

extension BiliAPI {
  /// Clear all watch history on the server.
  func clearHistory(owner: String) async throws {
    try await submit("/x/v2/history/clear", ["jsonp": "jsonp"], expectedAccount: owner)
  }

  /// Delete history entries by kid (comma-joined history keys).
  func deleteHistory(kids: [String], owner: String) async throws {
    try await submit(
      "/x/v2/history/delete",
      ["kid": kids.joined(separator: ","), "jsonp": "jsonp"],
      expectedAccount: owner)
  }

  /// Whether history recording is paused (shadow mode).
  func historyPaused(owner: String) async throws -> Bool {
    try await read("/x/v2/history/shadow", ["jsonp": "jsonp"], expectedAccount: owner, as: Bool.self)
  }

  func setHistoryPaused(_ paused: Bool, owner: String) async throws {
    try await submit(
      "/x/v2/history/shadow/set",
      ["switch": paused ? "true" : "false", "jsonp": "jsonp"],
      expectedAccount: owner)
  }

  /// Batch-remove from Watch Later by archive ids.
  func deleteLater(resources: [Int64], owner: String) async throws {
    try await submit(
      "/x/v2/history/toview/v2/dels",
      ["resources": resources.map(String.init).joined(separator: ",")],
      expectedAccount: owner)
  }
}

// Split from LiLite Sources/PiliNative/Playback/CloudHistory.swift lines 3-81: CloudWatchProgress reporter; HistorySettings view stays in the app layer.
import Foundation

@MainActor final class CloudWatchProgress {
  private static let sessions = NSHashTable<CloudWatchProgress>.weakObjects()
  init() { Self.sessions.add(self) }
  static func flushPending() async {
    let writes = sessions.allObjects.compactMap(\.writer)
    for write in writes { await write.value }
  }
  private var account: String?
  private var fields: [String: String] = [:]
  private var allowed = false
  private var last: Int?
  private var stamp = UUID()
  private var status: Task<Void, Never>?
  private var writer: Task<Void, Never>?
  func begin(uid: String?, fields: [String: String]) {
    stamp = UUID()
    let gen = stamp
    status?.cancel()
    account = uid
    self.fields = fields
    allowed = false
    last = nil
    guard let uid, UserDefaults.standard.object(forKey: "history.sync") as? Bool != false else {
      return
    }
    status = Task {
      let paused = try? await BiliAPI.shared.read(
        "/x/v2/history/shadow", ["jsonp": "jsonp"], expectedAccount: uid, as: Bool.self)
      if stamp == gen, !Task.isCancelled { allowed = paused == false }
    }
  }
  private enum Beat { case playing, resumed, final }
  /// While playing, like the original: one report per 5 seconds of progress since the last one.
  func record(_ seconds: Double, duration: Double, final: Bool = false) {
    send(seconds, duration: duration, beat: final ? .final : .playing)
  }
  /// Playback started or resumed: the original reports once 2 seconds have passed since the last.
  func resumed(_ seconds: Double, duration: Double) {
    send(seconds, duration: duration, beat: .resumed)
  }
  /// A seek moves the reference point, so the next report comes 5 seconds after the new position.
  func seeked(_ seconds: Double) {
    guard seconds.isFinite, seconds >= 0, seconds < Double(Int.max) else { return }
    last = Int(seconds)
  }
  private func send(_ seconds: Double, duration: Double, beat: Beat) {
    guard allowed, let account,
      UserDefaults.standard.object(forKey: "history.sync") as? Bool != false, seconds.isFinite,
      seconds > 0, seconds < Double(Int.max)
    else { return }
    let t = Int(seconds)
    // The original marks a finished video with -1 when it stops within a second of the end.
    let finished = duration > 0 && seconds >= duration - 1
    let value = finished ? -1 : t
    guard last != value else { return }
    switch beat {
    case .final: break
    case .resumed: guard finished || t - (last ?? 0) >= 2 else { return }
    case .playing: guard finished || t - (last ?? 0) >= 5 else { return }
    }
    last = value
    var f = fields
    f["played_time"] = "\(value)"
    let previous = writer
    writer = Task {
      await previous?.value
      try? await BiliAPI.shared.submit(
        "/x/click-interface/web/heartbeat", f, expectedAccount: account)
    }
  }
  func end(_ time: Double, duration: Double) {
    record(time, duration: duration, final: true)
    status?.cancel()
    stamp = UUID()
    allowed = false
    last = nil
    account = nil
  }
}

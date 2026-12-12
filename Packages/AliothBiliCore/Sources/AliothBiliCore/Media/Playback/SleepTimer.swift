// Split from LiLite Sources/PiliNative/Playback/SleepTimer.swift lines 4-190: PlaybackSleepTimer coordinator; button/form views and SleepExitStatus modifier stay in the app layer.
import AVFoundation
import Combine
import Foundation
import UIKit

@MainActor final class PlaybackSleepTimer: ObservableObject {
  static let shared = PlaybackSleepTimer()
  @Published private(set) var state = SleepDeadline.off
  @Published private(set) var homeRevision = 0
  private var wake: Task<Void, Never>?
  private var end: NSObjectProtocol?
  private weak var player: (any PlaybackEngine)?
  private var isLive = false
  // An item can be ready while somebody else is listening. It acquires the timer on playback.
  private final class OfferedVideo {
    weak var item: AnyObject?
    let onSleep: () -> Void
    init(_ item: AnyObject, _ onSleep: @escaping () -> Void) {
      self.item = item
      self.onSleep = onSleep
    }
  }
  private let prepared = NSMapTable<AnyObject, OfferedVideo>.weakToStrongObjects()
  func offerVideo(_ p: any PlaybackEngine, item: AnyObject, autoplay: Bool, onSleep: @escaping () -> Void) {
    prepared.setObject(OfferedVideo(item, onSleep), forKey: p)
    if autoplay || p.rate > 0 { beganVideo(p, item: item) }
  }
  func beganVideo(_ p: any PlaybackEngine, item: AnyObject) {
    guard let offer = prepared.object(forKey: p), offer.item === item else { return }
    prepared.removeObject(forKey: p)
    bind(p, item: item, handlesEnd: true, onSleep: offer.onSleep)
  }
  enum FinishAction: String, CaseIterable { case pause = "暂停播放", home = "返回首页", quit = "退出应用" }
  @Published private(set) var preparingExit = false
  @Published var exitIssue: String?
  private var action = FinishAction.pause, exitToken: UUID?, exitTask: Task<Void, Never>?

  private var pauseAtDeadline:(()->Void)?
  func bindPending(_ p: any PlaybackEngine, live: Bool = false, onSleep: (() -> Void)? = nil) {
    pauseAtDeadline=onSleep
    if let end {
      NotificationCenter.default.removeObserver(end)
      self.end = nil
    }
    if let previous = player, previous !== p {
      VideoScenePause.shared.userIntent(previous)
      previous.pause()
    }
    player = p
    isLive = live
  }
  func bind(_ p: any PlaybackEngine, item: AnyObject, live: Bool = false, handlesEnd: Bool = false, onSleep: (() -> Void)? = nil) {
    bindPending(p, live: live, onSleep: onSleep)
    if !handlesEnd {
      end = NotificationCenter.default.addObserver(
        forName: .AVPlayerItemDidPlayToEndTime, object: item, queue: .main
      ) { [weak self, weak p, weak item] _ in
        Task { @MainActor in
          if let p, let item, self?.player === p, p.playbackItem === item { _ = self?.didFinish(p) }
        }
      }
    }
  }
  func unbind(_ p: any PlaybackEngine) {
    prepared.removeObject(forKey: p)
    guard player === p else { return }
    if let end {
      NotificationCenter.default.removeObserver(end)
      self.end = nil
    }
    player = nil
    pauseAtDeadline=nil
    isLive = false
  }
  func schedule(minutes: Int, afterItem: Bool, action: FinishAction) {
    guard !preparingExit else { return }
    cancel()
    guard (1...1499).contains(minutes) else { return }
    self.action = action
    if action == .quit { exitToken = SleepExitFence.shared.arm() }
    state = .scheduled(Date().addingTimeInterval(Double(minutes) * 60), afterItem: afterItem)
    armWake()
  }
  private func armWake() {
    wake?.cancel()
    guard case .scheduled(let deadline, _) = state else { return }
    let delay = max(0, deadline.timeIntervalSinceNow)
    wake = Task {
      do {
        try await Task.sleep(for: .seconds(delay))
        self.check()
      } catch {}
    }
  }
  func check() {
    let now = Date()
    guard case .scheduled(let deadline, _) = state else { return }
    guard now >= deadline else {
      armWake()
      return
    }
    if state.expire(
      now: now, playing: player?.timeControlStatus != .paused && player != nil, live: isLive)
    {
      act()
    }
  }
  @discardableResult func didFinish(_ p: any PlaybackEngine) -> Bool {
    guard player === p else { return false }
    // Boundary case: the item may finish just as the timer expires, before the wake task runs.
    if case .scheduled(let deadline, _) = state, Date() >= deadline { state = .finishingItem }
    guard state.finish() else { return false }
    act()
    return true
  }
  private func act() {
    wake?.cancel()
    wake = nil
    if let player { VideoInterruptionRecovery.shared.clear(player) }
    VideoScenePause.shared.userIntent(player)
    player?.pause()
    pauseAtDeadline?()
    switch action {
    case .pause: break
    case .home: homeRevision &+= 1
    case .quit:
      if let token = exitToken, exitTask == nil {
        preparingExit = true
        exitTask = Task { await prepareQuit(token) }
      }
    }
  }
  private func prepareQuit(_ token: UUID) async {
    let fence = SleepExitFence.shared
    let background = UIApplication.shared.beginBackgroundTask(withName: "Save before sleep timer exit") { [weak self] in
      Task { @MainActor in self?.cancel() }
    }
    defer {
      if background != .invalid { UIApplication.shared.endBackgroundTask(background) }
      exitTask = nil
    }
    do {
      try Task.checkCancellation()
      NotificationCenter.default.post(name: SleepAppExit.checkpoint, object: nil)
      VideoInterruptionRecovery.shared.clear()
      VideoScenePause.shared.resetAll()
      ListenQueue.shared.stop()
      await CloudWatchProgress.flushPending()
      try Task.checkCancellation()
      try await Downloads.shared.checkpointForExit()
      guard UserDefaults.standard.synchronize() else { throw ServiceError("保存播放设置失败") }
      while fence.current(token) {
        try Task.checkCancellation()
        if fence.finish(token, perform: {
          SystemMediaControls.clearForExit()
          try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
          SleepAppExit.closeScenes(authorized: { fence.committed(token) }) { [weak self] error in
            Task { @MainActor in
              if fence.committed(token) { self?.exitIssue = error }
              await self?.finishedQuit(token)
            }
          }
        }) { return }
        try await Task.sleep(for: .milliseconds(150))
      }
    } catch {
      if !Task.isCancelled { exitIssue = error.localizedDescription }
    }
    await finishedQuit(token)
  }
  private func finishedQuit(_ token: UUID) async {
    guard exitToken == token else { return }
    SleepExitFence.shared.cancel(token)
    await Downloads.shared.releaseExitCheckpoint()
    exitToken = nil
    preparingExit = false
    action = .pause
  }
  func cancel() {
    wake?.cancel()
    wake = nil
    state = .off
    if let token = exitToken {
      SleepExitFence.shared.cancel(token)
      if preparingExit {
        if let task = exitTask { task.cancel() }
        else { Task { await finishedQuit(token) } }
      } else { exitToken = nil }
    }
    action = .pause
  }
}

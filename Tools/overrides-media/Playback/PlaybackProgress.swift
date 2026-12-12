// Split from LiLite Sources/PiliNative/Playback/PlaybackProgress.swift lines 6-16: PlaybackProgress publisher only; content/caption views stay in the app layer.
import Combine
import Foundation

@MainActor final class PlaybackProgress: ObservableObject {
  @Published private(set) var seconds = 0.0
  private var publishedAt = -Double.infinity

  func update(_ value: Double, immediate: Bool = false, host: Double = ProcessInfo.processInfo.systemUptime) {
    guard value.isFinite, value != seconds else { return }
    guard immediate || host - publishedAt >= 0.25 else { return }
    publishedAt = host
    seconds = value
  }
}

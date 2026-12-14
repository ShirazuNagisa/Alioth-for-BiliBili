import AVFoundation
import AliothDesignSystem
import Combine
import Observation
import SwiftUI
import UIKit

// MARK: - 播放宿主

/// 直播播放宿主。视图只依赖这层，不直接碰内核 `NativeLivePlayback`。
@MainActor
protocol LivePlaybackHosting: AnyObject {
  /// 内核自愈过程中会反复换 `AVPlayer` 实例，承载面必须跟着重建。
  var player: AVPlayer? { get }
  /// 唯一承载面。内联与全屏共用同一个 UIView / AVPlayerLayer，避免全屏时画面丢失。
  var surface: LivePlayerLayerView { get }
  /// 播放失败原因（未开播 / 无可用线路 / 线路中断），内核原文，可直接展示。
  var issue: String? { get }
  var isPlaying: Bool { get }
  /// 取流并开播。`owner` 为当前账号 UID，游客传空串。
  func open(roomID: Int64, title: String, anchor: String?, coverURL: URL?, owner: String) async
  func togglePlay()
  func stop()
}

/// 内核 `NativeLivePlayback` 的 App 适配层。
///
/// 取流（`liveStream`，quality 250 / 非纯音频）与自愈重连都留在内核；
/// 这里只把 `player` / `issue` 桥成 Observation 能观察的存储属性。
@MainActor
@Observable
final class LivePlaybackHost: LivePlaybackHosting {
  @ObservationIgnored private let playback = NativeLivePlayback()
  @ObservationIgnored private var cancellables = Set<AnyCancellable>()
  /// 内联与全屏共用，切换宿主时只移动这个 UIView，不重建 AVPlayerLayer。
  let surface = LivePlayerLayerView()

  private(set) var player: AVPlayer?
  private(set) var issue: String?
  private(set) var isPlaying = false

  init() {
    // `NativeLivePlayback` 是 `ObservableObject`：Observation 框架不跟踪
    // `@Published`，必须手动搬运；`objectWillChange` 在变更**之前**发出，
    // 所以取值让出一轮再读。
    playback.objectWillChange
      .sink { [weak self] _ in
        Task { @MainActor [weak self] in self?.refresh() }
      }
      .store(in: &cancellables)
  }

  func open(roomID: Int64, title: String, anchor: String?, coverURL: URL?, owner: String) async {
    guard roomID > 0 else {
      issue = "房间号无效"
      return
    }
    do {
      let source = try await BiliAPI.shared.liveStream(
        roomID, quality: 250, audioOnly: false, owner: owner)
      playback.open(source, room: roomID, title: title, artist: anchor, cover: coverURL)
      // 内核在内部 Task 里建好播放器才会给 `player`，这里先同步一次状态。
      refresh()
      playback.player?.play()
    } catch {
      // 取流失败（网络 / 风控 / 房间不存在）直接落错误态，界面给重试。
      issue = error.localizedDescription
      player = nil
    }
  }

  func togglePlay() {
    guard let current = playback.player else { return }
    if isPlaying {
      current.pause()
      isPlaying = false
    } else {
      current.play()
      isPlaying = true
    }
  }

  func stop() {
    playback.stop()
    refresh()
  }

  /// 把内核的播放器与失败原因搬进可观察状态。
  private func refresh() {
    let next = playback.player
    if let next {
      // 换了实例说明自愈重启过，内核总是自动起播。
      if next !== player { isPlaying = true }
      player = next
      surface.player = next
    } else {
      player = nil
      surface.player = nil
      isPlaying = false
    }
    issue = playback.issue
  }
}

// MARK: - 弹幕宿主

/// 直播弹幕宿主。视图只依赖这层，不直接碰内核 `LiveChat`。
@MainActor
protocol LiveChatHosting: AnyObject {
  var lines: [LiveChatLineModel] { get }
  /// 连接失败原因；nil 表示没有报错（内核没有「已连接」标志，别把它当连接成功）。
  var status: String? { get }
  /// 服务端推送的房间标题 / 观看人数（WebSocket `ROOM_CHANGE` / `WATCHED_CHANGE`）。
  var roomTitle: String? { get }
  var watchedText: String? { get }
  var online: Int64? { get }
  func connect(roomID: Int64, reader: String?) async
  func close()
}

/// 内核 `LiveChat` 的 App 适配层。
///
/// WebSocket 连接、心跳、去重与 250 条上限都在内核；这里只搬运展示子集。
@MainActor
@Observable
final class LiveChatHost: LiveChatHosting {
  @ObservationIgnored private let chat = LiveChat()
  @ObservationIgnored private var cancellables = Set<AnyCancellable>()

  private(set) var lines: [LiveChatLineModel] = []
  private(set) var status: String?
  private(set) var roomTitle: String?
  private(set) var watchedText: String?
  private(set) var online: Int64?
  @ObservationIgnored private var rawLineIDs: [UUID] = []

  init() {
    chat.objectWillChange
      .sink { [weak self] _ in
        Task { @MainActor [weak self] in self?.refresh() }
      }
      .store(in: &cancellables)
  }

  func connect(roomID: Int64, reader: String?) async {
    // 坑：`connect` 在身份不匹配时会**静默返回**（不写 `status`），
    // 因此这里不臆造「已连接」状态，只如实搬运内核给的错误。
    await chat.connect(roomID, reader: reader)
    refresh()
  }

  func close() {
    chat.close()
    refresh()
  }

  private func refresh() {
    let raw = chat.lines
    // 内核每次 `objectWillChange` 都会把最多 250 行交出来；只在追加时映射新增片段，
    // 避免每条弹幕都把整页重新分配一遍。头部被淘汰时前缀会变，退化为全量重建。
    if raw.count >= rawLineIDs.count,
      zip(raw.prefix(rawLineIDs.count), rawLineIDs).allSatisfy({ $0.id == $1 })
    {
      let appended = raw.dropFirst(rawLineIDs.count).map(LiveMapper.chat)
      if !appended.isEmpty {
        lines.append(contentsOf: appended)
        if lines.count > 250 { lines.removeFirst(lines.count - 250) }
      }
    } else {
      lines = raw.map(LiveMapper.chat)
    }
    rawLineIDs = raw.map(\.id)
    status = chat.status
    roomTitle = chat.roomTitle
    watchedText = chat.watched
    online = chat.online
  }
}

// MARK: - 承载面

/// 直播承载面：`AVPlayerLayer` 铺满，画面按 `resizeAspect` 居中。
///
/// `NativeLivePlayback` 自愈时会换 `AVPlayer` 实例，`updateUIView` 必须重新挂载；
/// 视图离开层级时解绑，避免占着播放器的输出。
struct LivePlayerSurface: UIViewRepresentable {
  /// 由 `LivePlaybackHost` 持有的唯一承载面；内联与全屏传的是同一个对象。
  let surface: LivePlayerLayerView

  func makeUIView(context: Context) -> LivePlayerLayerView { surface }

  func updateUIView(_ uiView: LivePlayerLayerView, context: Context) {}

  /// 不在这里卸 player：全屏模态会把同一个 view 移到新宿主，卸掉会丢画面。
  static func dismantleUIView(_ uiView: LivePlayerLayerView, coordinator: ()) {}
}

/// `AVPlayerLayer` 容器。
///
/// 同一时刻只允许一个 layer 承担画面输出，所以全屏时内联承载面必须卸载
/// （见 `LiveRoomView`），否则退出全屏后内联图层拿不到新帧。
final class LivePlayerLayerView: UIView {
  override class var layerClass: AnyClass { AVPlayerLayer.self }

  var playerLayer: AVPlayerLayer { layer as! AVPlayerLayer }

  var player: AVPlayer? {
    get { playerLayer.player }
    set {
      playerLayer.player = newValue
      playerLayer.videoGravity = .resizeAspect
    }
  }

  override init(frame: CGRect) {
    super.init(frame: frame)
    backgroundColor = .black
    playerLayer.videoGravity = .resizeAspect
  }

  required init?(coder: NSCoder) { nil }

  override func layoutSubviews() {
    super.layoutSubviews()
    playerLayer.frame = bounds
  }
}

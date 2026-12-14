import AVFoundation
import AliothDesignSystem
import Observation
import SwiftUI
import UIKit

/// 直播间：`AVPlayerLayer` 承载面 + 房间信息 + 弹幕列表。
///
/// 取流走内核 `liveStream`（quality 250 / 非纯音频）与 `NativeLivePlayback`，
/// 弹幕走内核 `LiveChat`；两者都包在 App 层宿主里（`LivePlayerSurface.swift`），
/// 本视图不引用任何内核类型。
///
/// 横屏全屏复用 `PlayerFullscreenPresenter`：宿主控制器只允许横屏，退出后请求回竖屏；
/// 同一时刻只挂一个 `AVPlayerLayer`，所以全屏期间内联承载面会卸载。
struct LiveRoomView: View {
  @Environment(\.accountModel) private var account
  @State private var model: LiveRoomViewModel

  init(roomID: Int64, room: LiveRoomModel? = nil) {
    _model = State(
      initialValue: LiveRoomViewModel(
        roomID: roomID, room: room, info: LiveRoomServiceAdapter()))
  }

  /// `#Preview` / 注入用：不碰内核。
  init(
    roomID: Int64,
    room: LiveRoomModel? = nil,
    info: any LiveRoomService,
    playback: any LivePlaybackHosting,
    chat: any LiveChatHosting
  ) {
    _model = State(
      initialValue: LiveRoomViewModel(
        roomID: roomID, room: room, info: info, playback: playback, chat: chat))
  }

  /// 当前账号 UID；游客是空串（内核 `expectedAccount` 用空串表示游客）。
  private var viewer: String { account?.status.profile?.uid ?? "" }

  var body: some View {
    VStack(spacing: 0) {
      stage
      infoBar
      Divider()
        .padding(.top, Spacing.s)
      chatHeader
      LiveChatSection(model: model)
    }
    .background(Color(uiColor: .systemBackground))
    .navigationTitle(model.anchorName ?? "直播间")
    .navigationBarTitleDisplayMode(.inline)
    .background(
      PlayerFullscreenPresenter(isPresented: model.isFullscreen) {
        AnyView(LiveFullscreenStage(model: model))
      }
      .allowsHitTesting(false)
    )
    .task { await model.start(viewer: viewer) }
    .onDisappear {
      // 全屏宿主盖上来时本视图也会收到 onDisappear；此时不能停流。
      if !model.isFullscreen { model.close() }
    }
  }

  // MARK: - 播放区

  private var stage: some View {
    ZStack {
      Color.black
      if model.player == nil, let coverURL = model.coverURL {
        // 开播前先用真实封面占位，避免整块黑屏。
        ArtworkImage(url: coverURL, placeholderSystemImage: "dot.radiowaves.left.and.right")
          .overlay(Color.black.opacity(0.45))
      }
      if let player = model.player, !model.isFullscreen {
        LivePlayerSurface(surface: model.surface)
          .frame(maxWidth: .infinity, maxHeight: .infinity)
      }
      if model.player == nil {
        if model.isLoading {
          ProgressView()
            .controlSize(.large)
            .tint(.white)
            .accessibilityLabel("正在连接直播")
        } else if let issue = model.playbackIssue {
          // 内核原文：直播间尚未开播 / 没有可用线路 / 线路连接中断。
          playbackFailure(issue)
        } else {
          Text("正在连接直播…")
            .font(.footnote)
            .foregroundStyle(.white.opacity(0.8))
        }
      }
    }
    .aspectRatio(Sizing.coverAspectRatio, contentMode: .fit)
    .frame(maxWidth: .infinity)
    .overlay(alignment: .bottom) { stageControls }
  }

  private func playbackFailure(_ message: String) -> some View {
    VStack(spacing: Spacing.m) {
      Image(systemName: "exclamationmark.triangle")
        .font(.title2)
      Text(message)
        .font(.footnote)
        .multilineTextAlignment(.center)
        .lineLimit(3)
      Button("重新连接") { Task { await model.retry(viewer: viewer) } }
        .buttonStyle(.borderedProminent)
    }
    .foregroundStyle(.white)
    .padding(Spacing.l)
  }

  @ViewBuilder private var stageControls: some View {
    if model.player != nil, !model.isFullscreen {
      HStack(spacing: Spacing.m) {
        stageButton(
          model.isPlaying ? "pause.fill" : "play.fill",
          label: model.isPlaying ? "暂停" : "播放"
        ) { model.togglePlay() }
        Spacer(minLength: 0)
        stageButton("arrow.up.left.and.arrow.down.right", label: "全屏") {
          model.toggleFullscreen()
        }
      }
      .padding(Spacing.m)
    }
  }

  private func stageButton(
    _ systemImage: String, label: String, action: @escaping () -> Void
  ) -> some View {
    Button(action: action) {
      Image(systemName: systemImage)
        .font(.system(size: 16, weight: .semibold))
        .frame(width: Sizing.minTapTarget, height: Sizing.minTapTarget)
        .foregroundStyle(.white)
        .glassEffect(.regular, in: .circle)
    }
    .buttonStyle(.plain)
    .accessibilityLabel(label)
  }

  // MARK: - 房间信息

  private var infoBar: some View {
    VStack(alignment: .leading, spacing: Spacing.s) {
      Text(model.title)
        .font(.headline)
        .lineLimit(2)
      HStack(spacing: Spacing.s) {
        if let avatarURL = model.avatarURL {
          AvatarView(url: avatarURL, size: .medium)
        }
        if let anchorName = model.anchorName {
          Text(anchorName)
            .font(.subheadline)
            .foregroundStyle(Color.secondary)
            .lineLimit(1)
        }
        Spacer(minLength: Spacing.s)
        if let watchedText = model.watchedText {
          Label(watchedText, systemImage: "eye")
            .font(.caption)
            .foregroundStyle(Color.secondary)
            .lineLimit(1)
        }
        if let online = model.online, online >= 0 {
          Label(CountFormatter.string(from: Int(clamping: online)), systemImage: "person.2")
            .font(.caption)
            .monospacedDigit()
            .foregroundStyle(Color.secondary)
            .lineLimit(1)
        }
      }
    }
    .frame(maxWidth: .infinity, alignment: .leading)
    .padding(.horizontal, Spacing.l)
    .padding(.vertical, Spacing.m)
  }

  // MARK: - 弹幕

  private var chatHeader: some View {
    let status = model.chatStatus
    return SectionHeader(
      title: "弹幕",
      subtitle: status,
      moreTitle: status == nil ? nil : "重连",
      onMore: status == nil ? nil : { model.reconnectChat(viewer: viewer) }
    )
    .padding(.horizontal, Spacing.l)
    .padding(.top, Spacing.m)
  }
}

// MARK: - 状态机

/// 直播间状态机。只依赖契约与 App 层宿主，`#Preview` 可以用 mock 完全脱离内核。
@MainActor
@Observable
final class LiveRoomViewModel {
  let roomID: Int64
  /// 从目录带进来的房间信息；深链接（`Route.live`）打开时为 nil。
  let room: LiveRoomModel?

  @ObservationIgnored private let info: any LiveRoomService
  @ObservationIgnored let playback: any LivePlaybackHosting
  @ObservationIgnored let chat: any LiveChatHosting

  /// `roomInfo` 的头部信息；失败时保持 nil，界面退回 `room` 的字段。
  private(set) var detail: LiveRoomDetailModel?
  private(set) var isLoading = false
  private(set) var isFullscreen = false

  private var hasStarted = false
  private var chatTask: Task<Void, Never>?

  init(
    roomID: Int64,
    room: LiveRoomModel?,
    info: any LiveRoomService,
    playback: any LivePlaybackHosting = LivePlaybackHost(),
    chat: any LiveChatHosting = LiveChatHost()
  ) {
    self.roomID = roomID
    self.room = room
    self.info = info
    self.playback = playback
    self.chat = chat
  }

  // MARK: - 播放

  var player: AVPlayer? { playback.player }
  var playbackIssue: String? { playback.issue }
  var isPlaying: Bool { playback.isPlaying }

  /// 标题优先级：房间详情 → 弹幕服务端推送 → 目录带入 → 兜底。
  var title: String {
    if let title = detail?.title, !title.isEmpty { return title }
    if let title = chat.roomTitle, !title.isEmpty { return title }
    return room?.title ?? "直播间"
  }

  var anchorName: String? { detail?.anchorName ?? room?.anchorName }
  var avatarURL: URL? { detail?.anchorAvatarURL }
  /// 开播前的占位封面：房间详情优先，退回目录卡片带的封面。
  var coverURL: URL? { detail?.coverURL ?? room?.coverURL }

  // MARK: - 弹幕

  var chatLines: [LiveChatLineModel] { chat.lines }
  var chatStatus: String? { chat.status }
  /// WebSocket 推送的「N 万人看过」文案，原样展示。
  var watchedText: String? { chat.watchedText ?? detail?.watchedText }
  var online: Int64? { chat.online }

  // MARK: - 生命周期

  /// 首次进入：并发取头部信息与取流，然后连弹幕。
  func start(viewer: String) async {
    guard !hasStarted else { return }
    hasStarted = true
    await load(viewer: viewer)
  }

  /// 播放失败后的「重新连接」：重拉流地址（内核没有重连 API，只能重新 open）。
  func retry(viewer: String) async {
    await load(viewer: viewer)
  }

  var surface: LivePlayerLayerView { playback.surface }

  func togglePlay() { playback.togglePlay() }

  func toggleFullscreen() { isFullscreen.toggle() }

  func reconnectChat(viewer: String) { startChat(viewer: viewer) }

  /// 页面真正离开时停流并断开弹幕。内核没有 `deinit` 清理，必须显式调用。
  func close() {
    chatTask?.cancel()
    chatTask = nil
    chat.close()
    playback.stop()
  }

  // MARK: - 私有

  private func load(viewer: String) async {
    guard !isLoading else { return }
    if playback.player == nil { isLoading = true }
    // 头部信息失败不影响播放：界面退回列表带入的房间信息。
    let headerTask = Task { await loadHeader(viewer: viewer) }
    await playback.open(
      roomID: roomID,
      title: room?.title ?? "直播",
      anchor: room?.anchorName,
      coverURL: room?.coverURL,
      owner: viewer
    )
    _ = await headerTask.value
    isLoading = false
    startChat(viewer: viewer)
  }

  private func loadHeader(viewer: String) async {
    guard let value = try? await info.header(roomID: roomID, viewer: viewer) else { return }
    guard value.roomID == roomID else { return }
    detail = value
  }

  private func startChat(viewer: String) {
    chatTask?.cancel()
    // 内核 `connect` 会等到连接结束才返回，必须放到独立任务里，不能挡住播放。
    chatTask = Task { [chat, roomID] in
      await chat.connect(roomID: roomID, reader: viewer.isEmpty ? nil : viewer)
    }
  }
}

// MARK: - 全屏

/// 全屏舞台：画面铺满，右侧在横屏时叠一条弹幕列表。
private struct LiveFullscreenStage: View {
  let model: LiveRoomViewModel

  var body: some View {
    GeometryReader { proxy in
      let landscape = proxy.size.width > proxy.size.height
      HStack(spacing: 0) {
        ZStack {
          Color.black
          if let player = model.player {
            LivePlayerSurface(surface: model.surface)
              .frame(maxWidth: .infinity, maxHeight: .infinity)
          } else if let issue = model.playbackIssue {
            VStack(spacing: Spacing.m) {
              Image(systemName: "exclamationmark.triangle")
                .font(.title2)
              Text(issue)
                .font(.callout)
                .multilineTextAlignment(.center)
                .lineLimit(3)
            }
            .foregroundStyle(.white)
            .padding(Spacing.xl)
          } else {
            ProgressView()
              .controlSize(.large)
              .tint(.white)
          }
          controls
        }
        if landscape, !model.chatLines.isEmpty {
          chatPanel
            .frame(width: min(360, max(280, proxy.size.width * 0.3)))
            .transition(.move(edge: .trailing))
        }
      }
      .ignoresSafeArea()
    }
    .background(Color.black)
    // 画面是黑的：在浅色系统主题下也按深色渲染，弹幕文字才不会变成黑字。
    .environment(\.colorScheme, .dark)
  }

  private var controls: some View {
    VStack {
      HStack(alignment: .top, spacing: Spacing.m) {
        Button {
          model.toggleFullscreen()
        } label: {
          Image(systemName: "xmark")
            .font(.system(size: 16, weight: .semibold))
            .frame(width: Sizing.minTapTarget, height: Sizing.minTapTarget)
            .glassEffect(.regular, in: .circle)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("退出全屏")
        VStack(alignment: .leading, spacing: Spacing.xxs) {
          Text(model.title)
            .font(.subheadline.weight(.semibold))
            .lineLimit(1)
          if let anchorName = model.anchorName {
            Text(anchorName)
              .font(.caption)
              .foregroundStyle(.secondary)
              .lineLimit(1)
          }
        }
        Spacer(minLength: 0)
      }
      Spacer(minLength: 0)
      HStack(spacing: Spacing.m) {
        if model.player != nil {
          Button {
            model.togglePlay()
          } label: {
            Image(systemName: model.isPlaying ? "pause.fill" : "play.fill")
              .font(.system(size: 16, weight: .semibold))
              .frame(width: Sizing.minTapTarget, height: Sizing.minTapTarget)
              .glassEffect(.regular, in: .circle)
          }
          .buttonStyle(.plain)
          .accessibilityLabel(model.isPlaying ? "暂停" : "播放")
        }
        Spacer(minLength: 0)
      }
    }
    .padding(Spacing.m)
    .safeAreaPadding()
    .foregroundStyle(.white)
  }

  private var chatPanel: some View {
    VStack(alignment: .leading, spacing: Spacing.s) {
      HStack(spacing: Spacing.s) {
        Text("弹幕")
          .font(.subheadline.weight(.semibold))
        if let status = model.chatStatus {
          Text(status)
            .font(.caption2)
            .foregroundStyle(.red)
            .lineLimit(1)
        }
      }
      LiveChatSection(model: model)
    }
    .padding(.vertical, Spacing.m)
    .frame(maxHeight: .infinity, alignment: .top)
    .background(Color.black.opacity(0.65))
  }
}

// MARK: - 弹幕列表

/// 弹幕观察的隔离层：只有这个子树随弹幕数组失效，播放器和房间头部不重算。
private struct LiveChatSection: View {
  let model: LiveRoomViewModel

  var body: some View {
    LiveChatList(lines: model.chatLines)
  }
}

/// 简单弹幕列表：可滚动、新消息自动到底。
private struct LiveChatList: View {
  let lines: [LiveChatLineModel]

  @Environment(\.accessibilityReduceMotion) private var reduceMotion

  @ViewBuilder var body: some View {
    if lines.isEmpty {
      VStack {
        Spacer(minLength: 0)
        Text("暂无弹幕")
          .font(.footnote)
          .foregroundStyle(Color.secondary)
        Spacer(minLength: 0)
      }
      .frame(maxWidth: .infinity, maxHeight: .infinity)
    } else {
      ScrollViewReader { proxy in
        ScrollView {
          LazyVStack(alignment: .leading, spacing: Spacing.s) {
            ForEach(lines) { line in
              row(line)
                .id(line.id)
            }
          }
          .padding(.horizontal, Spacing.l)
          .padding(.vertical, Spacing.s)
        }
        .scrollIndicators(.hidden)
        .defaultScrollAnchor(.bottom)
        .onChange(of: lines.last?.id) { _, id in
          guard let id else { return }
          if reduceMotion {
            proxy.scrollTo(id, anchor: .bottom)
          } else {
            withAnimation(Motion.quick) { proxy.scrollTo(id, anchor: .bottom) }
          }
        }
      }
    }
  }

  private func row(_ line: LiveChatLineModel) -> some View {
    HStack(alignment: .firstTextBaseline, spacing: Spacing.s) {
      if !line.name.isEmpty {
        Text(line.name)
          .font(.caption.weight(.semibold))
          .foregroundStyle(Color.secondary)
          .lineLimit(1)
      }
      Text(line.text)
        .font(.footnote)
        .foregroundStyle(Color.primary)
    }
    .frame(maxWidth: .infinity, alignment: .leading)
    .padding(.horizontal, Spacing.s)
    .padding(.vertical, line.isSuperChat ? Spacing.s : 0)
    .background {
      if line.isSuperChat {
        RoundedRectangle(cornerRadius: CornerRadius.badge, style: .continuous)
          .fill(Color.accentColor.opacity(0.16))
      }
    }
    .accessibilityElement(children: .combine)
  }
}

// MARK: - 预览

@MainActor
private final class PreviewLivePlayback: LivePlaybackHosting {
  var player: AVPlayer? { nil }
  let surface = LivePlayerLayerView()
  var issue: String? { "直播间尚未开播" }
  var isPlaying: Bool { false }
  func open(roomID: Int64, title: String, anchor: String?, coverURL: URL?, owner: String) async {}
  func togglePlay() {}
  func stop() {}
}

@MainActor
private final class PreviewLiveChat: LiveChatHosting {
  let lines: [LiveChatLineModel]
  var status: String?
  var roomTitle: String? { "示例直播间" }
  var watchedText: String? { "1.2 万人看过" }
  var online: Int64? { 3_210 }

  init(lines: [LiveChatLineModel], status: String? = nil) {
    self.lines = lines
    self.status = status
  }

  func connect(roomID: Int64, reader: String?) async {}
  func close() {}
}

@MainActor
private final class PreviewLiveRoomService: LiveRoomService {
  func header(roomID: Int64, viewer: String) async throws -> LiveRoomDetailModel {
    LiveRoomDetailModel(
      roomID: roomID,
      title: "示例直播间",
      anchorName: "示例主播",
      anchorAvatarURL: PreviewFixtures.artworkURLs[1],
      coverURL: PreviewFixtures.artworkURLs[0]
    )
  }
}

private enum LiveRoomPreviewData {
  static let room = LiveRoomModel(
    id: 5_149_261,
    title: "示例直播间 · 这是一个会换行的房间标题",
    anchorName: "示例主播",
    coverURL: PreviewFixtures.artworkURLs[0]
  )

  static let lines: [LiveChatLineModel] = [
    LiveChatLineModel(id: "1", name: "观众甲", text: "晚上好"),
    LiveChatLineModel(id: "2", name: "观众乙", text: "这个弹幕列表会随着新消息自动滚到底部"),
    LiveChatLineModel(
      id: "3", name: "醒目留言", text: "这条是 SuperChat 样式的醒目留言", isSuperChat: true),
    LiveChatLineModel(id: "4", name: "观众丙", text: "一条比较长的弹幕，用来检查换行和行高是否正常。"),
  ]
}

#Preview("直播间 · 未开播") {
  NavigationStack {
    LiveRoomView(
      roomID: LiveRoomPreviewData.room.id,
      room: LiveRoomPreviewData.room,
      info: PreviewLiveRoomService(),
      playback: PreviewLivePlayback(),
      chat: PreviewLiveChat(lines: LiveRoomPreviewData.lines)
    )
  }
  .environment(\.accountModel, AccountModel.preview(.guest))
  .previewArtworkLoader()
}

#Preview("直播间 · 弹幕连接失败") {
  NavigationStack {
    LiveRoomView(
      roomID: LiveRoomPreviewData.room.id,
      room: LiveRoomPreviewData.room,
      info: PreviewLiveRoomService(),
      playback: PreviewLivePlayback(),
      chat: PreviewLiveChat(lines: [], status: "未连接到弹幕服务器")
    )
  }
  .environment(\.accountModel, AccountModel.preview(.guest))
  .previewArtworkLoader()
}

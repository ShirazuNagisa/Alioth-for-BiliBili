import AVFoundation
import SwiftUI

/// Live room: AVPlayer surface from NativeLivePlayback + LiveChat WebSocket lines.
struct LiveRoomView: View {
  let room: LiveRoom
  @EnvironmentObject private var accounts: AccountContext
  @StateObject private var playback = NativeLivePlayback()
  @StateObject private var chat = LiveChat()
  @State private var playing = false
  @State private var openError: String?

  var body: some View {
    VStack(spacing: 0) {
      ZStack {
        Color.black
        if let player = playback.player {
          LiveSurface(player: player)
        } else {
          ProgressView().tint(.white)
        }
      }
      .aspectRatio(16 / 9, contentMode: .fit)
      .background(.black)

      HStack(spacing: 10) {
        Button { togglePlay() } label: {
          Image(systemName: playing ? "pause.fill" : "play.fill")
            .frame(width: 40, height: 40)
        }
        .buttonStyle(.glass)
        VStack(alignment: .leading, spacing: 2) {
          Text(room.title).font(.subheadline.weight(.semibold)).lineLimit(1)
          if let uname = room.uname {
            Text(uname).font(.caption).foregroundStyle(.secondary)
          }
        }
        Spacer()
        if let issue = openError ?? playback.issue {
          Text(issue).font(.caption).foregroundStyle(.red).lineLimit(2)
        }
      }
      .padding(12)

      Divider()

      ScrollViewReader { proxy in
        List(chat.lines) { line in
          HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(line.name)
              .font(.caption.weight(.semibold))
              .foregroundStyle(.secondary)
            Text(line.text).font(.subheadline)
          }
          .listRowSeparator(.hidden)
          .id(line.id)
        }
        .listStyle(.plain)
        .onChange(of: chat.lines.count) { _, _ in
          if let last = chat.lines.last {
            withAnimation { proxy.scrollTo(last.id, anchor: .bottom) }
          }
        }
      }
    }
    .background(Color(uiColor: .systemBackground))
    .navigationTitle(room.uname ?? "直播间")
    .navigationBarTitleDisplayMode(.inline)
    .task {
      await openRoom()
    }
    .onDisappear {
      chat.close()
      playback.player?.pause()
    }
  }

  private func openRoom() async {
    let owner = accounts.state.owner(.role(.video)) ?? ""
    async let stream: Void = {
      do {
        let source = try await BiliAPI.shared.liveStream(room.roomid, quality: 250, audioOnly: false, owner: owner)
        playback.open(source, room: room.roomid, title: room.title, artist: room.uname, cover: httpsURL(room.cover ?? ""))
        playback.player?.play()
        playing = true
      } catch {
        openError = error.localizedDescription
      }
    }()
    async let socket: Void = chat.connect(room.roomid, reader: owner.isEmpty ? nil : owner)
    _ = await (stream, socket)
  }

  private func togglePlay() {
    if playing {
      playback.player?.pause()
    } else {
      playback.player?.play()
    }
    playing.toggle()
  }
}

private struct LiveSurface: UIViewRepresentable {
  let player: AVPlayer

  func makeUIView(context: Context) -> LiveSurfaceView {
    let view = LiveSurfaceView()
    view.player = player
    return view
  }

  func updateUIView(_ uiView: LiveSurfaceView, context: Context) {
    uiView.player = player
  }
}

private final class LiveSurfaceView: UIView {
  var player: AVPlayer? {
    get { playerLayer.player }
    set { playerLayer.player = newValue }
  }

  override class var layerClass: AnyClass { AVPlayerLayer.self }
  private var playerLayer: AVPlayerLayer { layer as! AVPlayerLayer }

  override init(frame: CGRect) {
    super.init(frame: frame)
    backgroundColor = .black
    playerLayer.videoGravity = .resizeAspect
  }

  required init?(coder: NSCoder) { nil }
}

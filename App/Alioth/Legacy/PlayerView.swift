import AVFoundation
import AVKit
import SwiftUI
import UIKit

/// Player page: video rect (theater) centered on black, danmaku confined to the
/// video frame, glass transport bar overlaid at the frame's bottom edge.
struct PlayerView: View {
  let video: Video
  @StateObject private var model = PlayerModel()
  @State private var cid: Int64
  @State private var scrubbing: Double?
  @State private var showCast = false
  @State private var fullscreen = false

  init(video: Video, cid initialCID: Int64? = nil) {
    self.video = video
    _cid = State(initialValue: initialCID ?? video.cid ?? video.pages?.first?.cid ?? 0)
  }

  private var aspect: CGFloat {
    let size = model.pictureSize
    guard size.width > 0, size.height > 0 else { return 16.0 / 9.0 }
    return size.width / size.height
  }

  var body: some View {
    GeometryReader { geo in
      let rect = fittedRect(in: geo.size, aspect: aspect)
      ZStack {
        Color.black.ignoresSafeArea()

        PlayerSurface(model: model)
          .frame(width: rect.width, height: rect.height)
          .background(.black)
          .overlay {
            BulletOverlayView(items: model.bullets, time: model.seconds, revision: model.revision, clock: model.engine, inspector: model.bulletInspector)
          }
          .clipShape(.rect(cornerRadius: fullscreen ? 0 : 0))
          .position(x: geo.size.width / 2, y: geo.size.height / 2)

        VStack(spacing: 12) {
          Spacer()
          if let error = model.error {
            Label(error, systemImage: "exclamationmark.triangle")
              .font(.footnote)
              .foregroundStyle(.white)
              .multilineTextAlignment(.center)
              .padding(.horizontal, 14)
              .padding(.vertical, 8)
              .background(.black.opacity(0.72), in: .capsule)
          }
          controls(rectWidth: rect.width)
        }
        .frame(width: geo.size.width)
      }
    }
    .background(.black)
    .toolbar(.hidden, for: .tabBar)
    .navigationBarTitleDisplayMode(.inline)
    .toolbar {
      ToolbarItem(placement: .topBarTrailing) {
        Button { showCast = true } label: {
          Label("投屏", systemImage: "airplayvideo")
        }
        .disabled(cid == 0)
      }
      if let pages = video.pages, pages.count > 1 {
        ToolbarItem(placement: .topBarTrailing) {
          Menu {
            ForEach(pages) { part in
              Button { select(part.cid) } label: {
                if part.cid == cid { Label(part.part, systemImage: "checkmark") }
                else { Text(part.part) }
              }
            }
          } label: {
            Label("选集", systemImage: "list.bullet")
          }
        }
      }
    }
    .task(id: cid) {
      if cid == 0 {
        if let detail = try? await BiliAPI.shared.detail(video.bvid),
          let resolved = detail.cid ?? detail.pages?.first?.cid, resolved > 0
        {
          cid = resolved
          return
        }
      }
      await model.load(
        video.bvid, cid: cid, aid: video.aid, playNow: true,
        mediaTitle: .init(title: video.title, cover: httpsURL(video.pic)))
    }
    .onDisappear { model.stop() }
    .sheet(isPresented: $showCast) {
      CastView(
        subject: .archive(bvid: video.bvid, aid: video.aid, cid: cid, title: video.title, quality: model.quality),
        player: model.engine)
    }
  }

  private func fittedRect(in bounds: CGSize, aspect: CGFloat) -> CGSize {
    guard bounds.width > 0, bounds.height > 0, aspect > 0 else { return bounds }
    if fullscreen { return bounds }
    var width = bounds.width
    var height = width / aspect
    if height > bounds.height {
      height = bounds.height
      width = height * aspect
    }
    return CGSize(width: width, height: height)
  }

  private func controls(rectWidth: CGFloat) -> some View {
    HStack(spacing: 12) {
      Button { model.toggle() } label: {
        Image(systemName: model.playing ? "pause.fill" : "play.fill")
          .font(.title3)
          .frame(width: 44, height: 44)
      }
      .buttonStyle(.glass)
      .tint(.white)

      Text(clockText(scrubbing ?? model.seconds))
        .font(.caption.monospacedDigit())
        .foregroundStyle(.white)
      Slider(
        value: Binding(
          get: { scrubbing ?? model.seconds },
          set: { scrubbing = $0 }),
        in: 0...max(model.duration, 0.1)
      ) { editing in
        if !editing, let target = scrubbing {
          model.seek(target)
          scrubbing = nil
        }
      }
      .tint(.white)
      Text(clockText(model.duration))
        .font(.caption.monospacedDigit())
        .foregroundStyle(.white)

      if model.quality > 0 {
        Text("\(model.quality)P")
          .font(.caption.weight(.semibold))
          .foregroundStyle(.white)
          .padding(.horizontal, 8)
          .padding(.vertical, 4)
          .glassEffect(.regular, in: .capsule)
      }

      Button { fullscreen.toggle() } label: {
        Image(systemName: fullscreen ? "arrow.down.right.and.arrow.up.left" : "arrow.up.left.and.arrow.down.right")
          .frame(width: 36, height: 36)
      }
      .buttonStyle(.glass)
      .tint(.white)
    }
    .padding(12)
    .frame(maxWidth: min(rectWidth, 760))
    .glassEffect(.regular, in: .rect(cornerRadius: 20))
    .padding(.horizontal, 16)
    .padding(.bottom, 20)
  }

  private func select(_ newCID: Int64) {
    cid = newCID
  }
}

/// Hosts the active engine's surface: mpv drawable host or AVPlayerLayer.
private struct PlayerSurface: UIViewRepresentable {
  let model: PlayerModel

  func makeUIView(context: Context) -> UIView {
    if let mpv = model.engine as? MPVPlayer {
      let host = MPVVideoSurface.Host(player: mpv, slot: nil, gravity: "fit")
      host.backgroundColor = .black
      return host
    }
    let view = AVSurfaceView()
    view.backgroundColor = .black
    view.player = model.engine as? AVPlayer
    return view
  }

  func updateUIView(_ uiView: UIView, context: Context) {
    if let host = uiView as? MPVVideoSurface.Host {
      host.configure(gravity: "fit")
    }
  }
}

private final class AVSurfaceView: UIView, AVPictureInPictureControllerDelegate {
  var player: AVPlayer? {
    get { playerLayer.player }
    set {
      playerLayer.player = newValue
      if pip == nil, newValue != nil, AVPictureInPictureController.isPictureInPictureSupported() {
        let controller = AVPictureInPictureController(playerLayer: playerLayer)
        controller?.canStartPictureInPictureAutomaticallyFromInline = true
        controller?.delegate = self
        pip = controller
      }
    }
  }

  private var pip: AVPictureInPictureController?

  override class var layerClass: AnyClass { AVPlayerLayer.self }
  private var playerLayer: AVPlayerLayer { layer as! AVPlayerLayer }
}

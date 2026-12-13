import AVFoundation
import SwiftUI
import UIKit

/// Danmaku overlay: builds a BulletScene plan off the main thread and hosts the
/// media layer's BulletLayer.Surface. Recreated from upstream BulletOverlay.
struct BulletOverlayView: View {
  let items: [Bullet]
  let time: Double
  let revision: UUID
  var clock: (any PlaybackEngine)?
  var inspector: BulletInspector?

  @AppStorage("dm.opacity") private var opacity = 1.0
  @AppStorage("dm.area") private var displayArea = 0.5
  @AppStorage("dm.blocked") private var blocked = ""
  @AppStorage(DanmakuStyle.key) private var storedStyle = Data()
  @AppStorage("dm.fontSize") private var normal = 15.0
  @AppStorage("dm.fullFontSize") private var full = 18.0
  @ObservedObject private var cloud = AccountBulletRules.shared
  @State private var layout: BulletScene?
  @Environment(\.scenePhase) private var scene
  @Environment(\.displayScale) private var displayScale

  private var point: Double { normal }

  private struct LayoutKey: Equatable {
    let size: CGSize
    let revision: UUID
    let area: Double, inspect: Bool
    let blocked: String
    let point: Double, scale: Double
    let style: Data
    let cloudRevision: UUID
  }

  var body: some View {
    GeometryReader { geo in
      BulletSurfaceRepresentable(
        scene: opacity > 0 && scene == .active ? layout : nil,
        player: clock, inspector: inspector, fps: 0)
        .opacity(opacity)
        .task(
          id: LayoutKey(
            size: geo.size, revision: revision, area: displayArea,
            inspect: opacity > 0, blocked: blocked, point: point,
            scale: displayScale, style: storedStyle, cloudRevision: cloud.revision)
        ) {
          guard opacity > 0, !items.isEmpty else {
            layout = nil
            inspector?.locate = nil
            inspector?.snapshot = nil
            inspector?.clearTimeline()
            return
          }
          let config = DanmakuStyle.decode(storedStyle)
          let uid = try? await AccountJar.shared.current()?.id
          let rules = cloud.rows(uid)
          let owner = uid.map(DanmakuStyle.senderHash)
          guard !Task.isCancelled else { return }
          let items = self.items, keywords = blocked, point = self.point
          let scale = displayScale
          let size = geo.size, area = displayArea
          let work = Task.detached(priority: .userInitiated) {
            let font = UIFont.systemFont(ofSize: point, weight: BulletRasterCache.weight(config.fontWeight))
            let badge = UIFont.systemFont(ofSize: point * 0.6, weight: BulletRasterCache.weight(config.fontWeight))
            return try BulletLayoutPlan.prepare(
              items, style: config, keywords: keywords, own: owner,
              cloud: CloudBulletMatcher(rules), size: size, area: area, point: point
            ) { text, isBadge in
              (text as NSString).size(withAttributes: [.font: isBadge ? badge : font]).width
            }
          }
          let plan: BulletLayoutPlan
          do {
            plan = try await withTaskCancellationHandler { try await work.value } onCancel: { work.cancel() }
          } catch { return }
          guard !Task.isCancelled else { return }
          var shape = Hasher()
          shape.combine(size.width); shape.combine(size.height); shape.combine(area); shape.combine(keywords)
          shape.combine(owner); shape.combine(cloud.revision)
          layout = BulletScene(plan: plan, style: config, point: point, scale: scale, rules: shape.finalize())
          if opacity <= 0 {
            inspector?.locate = nil; inspector?.snapshot = nil; inspector?.clearTimeline()
          }
        }
    }
    .clipped()
    .allowsHitTesting(false)
    .accessibilityHidden(true)
    .onReceive(NotificationCenter.default.publisher(for: clock?.engineKind == .mpv ? .piliEngineTimeJumped : AVPlayerItem.timeJumpedNotification)) { note in
      if let item = note.object as AnyObject?, item === clock?.playbackItem {
        inspector?.clearTimeline()
      }
    }
    .onDisappear {
      inspector?.locate = nil
      inspector?.snapshot = nil
      inspector?.clearTimeline()
      inspector?.playhead = nil
    }
  }
}

/// SwiftUI wrapper for the media layer's bullet surface (upstream BulletLayerSurface).
private struct BulletSurfaceRepresentable: UIViewRepresentable {
  let scene: BulletScene?
  let player: (any PlaybackEngine)?
  let inspector: BulletInspector?
  let fps: Int

  func makeUIView(context: Context) -> BulletLayer.Surface {
    BulletLayer.Surface()
  }

  func updateUIView(_ view: BulletLayer.Surface, context: Context) {
    view.configure(scene, player, inspector, fps)
  }

  static func dismantleUIView(_ view: BulletLayer.Surface, coordinator: ()) {
    view.close()
  }
}

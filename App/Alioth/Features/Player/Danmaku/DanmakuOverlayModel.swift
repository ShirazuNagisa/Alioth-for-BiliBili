import AVFoundation
import Combine
import Foundation
import Observation
import UIKit

/// 弹幕叠加层的数据管线：订阅内核已发布的弹幕、在后台重算 `BulletLayoutPlan`、构建 `BulletScene`，
/// 并向内核的 `BulletInspector` 注入命中测试 / 当前屏快照 / 播放头三个闭包。
///
/// 布局只在「尺寸 / 弹幕集合 / 样式 / 屏蔽词 / 账号规则」变化时重算；seek 不重建——
/// `BulletLayer.Surface` 的 Core Animation 时间基跟着播放引擎走。
@MainActor
@Observable
final class DanmakuOverlayModel {
  struct PlanRequest {
    let items: [Bullet]
    let style: DanmakuStyle
    let keywords: String
    let size: CGSize
    let area: Double
    let point: Double
    let scale: CGFloat
    /// 全屏与内联两个宿主同时存在时，只有前台那一个可以占用共享的 inspector。
    let injectsInspector: Bool
  }

  private(set) var scene: BulletScene?
  /// 弹幕集合变化的代次：订阅到 `bullets` / `revision` 后自增，驱动视图重新 prepare。
  private(set) var dataRevision = UUID()

  @ObservationIgnored private weak var player: PlayerModel?
  @ObservationIgnored private var bag = Set<AnyCancellable>()
  /// 账号在播放期间不变；缓存一次，避免打字 / 拖动设置时反复读钥匙串。
  @ObservationIgnored private var cachedOwner: String??

  // MARK: - 订阅

  /// 订阅播放模型。分段加载、发送回填、撤回都会 bump `revision`，两条流合并后去抖一次重算。
  func attach(_ player: PlayerModel) {
    guard self.player !== player else { return }
    bag.removeAll()
    self.player = player
    Publishers.Merge(
      player.$revision.map { _ in () },
      player.$bullets.map { _ in () }
    )
    .dropFirst(2)
    .debounce(for: .milliseconds(120), scheduler: RunLoop.main)
    .sink { [weak self] _ in
      MainActor.assumeIsolated { self?.dataRevision = UUID() }
    }
    .store(in: &bag)
  }

  func detach() {
    bag.removeAll()
    player = nil
    scene = nil
    cachedOwner = nil
  }

  /// 释放注入到内核 inspector 的闭包。只在当前宿主仍是前台时调用，避免抢走全屏那一份。
  func releaseInspector() {
    guard let inspector = player?.bulletInspector else { return }
    inspector.locate = nil
    inspector.snapshot = nil
    inspector.playhead = nil
    inspector.clearTimeline()
  }

  // MARK: - 布局

  /// 重算并安装一份新场景。调用方（`.task(id:)`）已经保证取消语义。
  func prepare(_ request: PlanRequest) async {
    guard let player else { return }
    let inspector = player.bulletInspector
    guard request.size.width > 1, request.size.height > 1 else { return }
    guard !request.items.isEmpty else {
      scene = nil
      if request.injectsInspector { releaseInspector() }
      return
    }

    // 账号级云端规则按 owner 存放；取不到账号就按游客（空规则）布局。
    let owner: String?
    if let cachedOwner {
      owner = cachedOwner
    } else {
      let fetched = try? await AccountJar.shared.current(.role(.main))?.id
      guard !Task.isCancelled else { return }
      cachedOwner = .some(fetched)
      owner = fetched
    }
    let own = owner.map(DanmakuStyle.senderHash)
    let rules = AccountBulletRules.shared.rows(owner)

    let items = request.items
    let style = request.style
    let keywords = request.keywords
    let size = request.size
    let area = request.area
    let point = request.point
    let scale = request.scale

    let work = Task.detached(priority: .userInitiated) { () throws -> BulletLayoutPlan in
      let font = UIFont.systemFont(ofSize: point, weight: BulletRasterCache.weight(style.fontWeight))
      let badge = UIFont.systemFont(
        ofSize: point * 0.6, weight: BulletRasterCache.weight(style.fontWeight))
      return try BulletLayoutPlan.prepare(
        items, style: style, keywords: keywords, own: own,
        cloud: CloudBulletMatcher(rules), size: size, area: area, point: point
      ) { text, isBadge in
        (text as NSString).size(withAttributes: [.font: isBadge ? badge : font]).width
      }
    }
    let plan: BulletLayoutPlan
    do {
      plan = try await withTaskCancellationHandler {
        try await work.value
      } onCancel: {
        work.cancel()
      }
    } catch {
      return
    }
    // `DanmakuStyle.visible` 在取消时返回空数组而不是抛错，必须再判一次。
    guard !Task.isCancelled else { return }

    var shape = Hasher()
    shape.combine(size.width)
    shape.combine(size.height)
    shape.combine(area)
    shape.combine(keywords)
    shape.combine(own)
    shape.combine(point)
    let next = BulletScene(
      plan: plan, style: style, point: point, scale: scale, rules: shape.finalize())
    scene = next
    if request.injectsInspector {
      inject(
        plan: plan, inspector: inspector, point: point, lineHeight: style.lineHeight,
        fontWeight: style.fontWeight, size: size)
    }
  }

  // MARK: - 点选

  /// 命中测试全部按 `BulletTrackFrame.rect` / `SpecialBullet.frame` 反推，和 Surface 的动画几何一致。
  private func inject(
    plan: BulletLayoutPlan, inspector: BulletInspector, point: Double, lineHeight: Double,
    fontWeight: Int, size: CGSize
  ) {
    let engine = player?.engine
    let fallback = player?.seconds ?? 0
    let step = point * lineHeight
    let bars = plan.rows
    let effects = plan.special

    func rowPick(_ index: Int, at time: Double, point location: CGPoint?) -> BulletPick? {
      let placement = bars[index]
      guard
        let rect = BulletTrackFrame.rect(
          mode: placement.mode, lane: placement.lane, width: placement.width, point: point,
          step: step, elapsed: time - placement.bullet.time, duration: placement.duration,
          size: size),
        CGRect(origin: .zero, size: size).intersects(rect),
        location.map({ rect.insetBy(dx: -1, dy: -1).contains($0) }) ?? true
      else { return nil }
      return BulletPick(
        index: index, sample: time, duration: placement.duration, bullet: placement.bullet,
        rect: rect, text: placement.bullet.text)
    }

    func effectPick(_ index: Int, at time: Double, point location: CGPoint?) -> BulletPick? {
      let bullet = effects[index]
      guard let special = bullet.special else { return nil }
      let elapsed = time - bullet.time
      guard elapsed >= 0, elapsed < special.duration else { return nil }
      let frame = special.frame(elapsed)
      let tilt = cos(special.tilt * .pi / 180)
      guard frame.opacity > 0.01, abs(tilt) > 0.001 else { return nil }
      let transform = CGAffineTransform(
        translationX: frame.x * size.width, y: frame.y * size.height
      )
      .rotated(by: special.angle * .pi / 180)
      .scaledBy(x: tilt, y: 1)
      let font = UIFont.systemFont(
        ofSize: min(8192, max(1, bullet.fontSize)), weight: BulletRasterCache.weight(fontWeight))
      let rect = CGRect(
        origin: .zero, size: (special.text as NSString).size(withAttributes: [.font: font]))
      guard location.map({ rect.contains($0.applying(transform.inverted())) }) ?? true else {
        return nil
      }
      return BulletPick(
        index: index, sample: time, duration: special.duration, bullet: bullet,
        rect: rect.applying(transform), text: special.text)
    }

    func shifted(_ pick: BulletPick, at time: Double, point location: CGPoint?) -> BulletPick? {
      if pick.bullet.special != nil {
        return BulletLayer.row(pick, in: effects, bullet: { $0 }).flatMap {
          effectPick($0, at: time, point: location)
        }
      }
      return BulletLayer.row(pick, in: bars, bullet: { $0.bullet }).flatMap {
        rowPick($0, at: time, point: location)
      }
    }

    inspector.playhead = { [weak engine] in
      engine?.currentTime().seconds ?? fallback
    }
    inspector.snapshot = { [weak inspector] in
      let now = engine?.currentTime().seconds ?? fallback
      guard now.isFinite else { return [] }
      let extra = inspector?.pauseClock.visible(at: now) ?? []
      var fixed = [Bullet](), scrolling = [Bullet](), advanced = [Bullet]()
      func add(_ bullet: Bullet) {
        if bullet.special != nil {
          advanced.append(bullet)
        } else if bullet.mode == 4 || bullet.mode == 5 {
          fixed.append(bullet)
        } else {
          scrolling.append(bullet)
        }
      }
      let extent = CGRect(origin: .zero, size: size)
      for index in plan.regular(at: now) {
        let placement = bars[index]
        guard
          !extra.contains(where: { $0.0.bullet == placement.bullet }),
          let rect = BulletTrackFrame.rect(
            mode: placement.mode, lane: placement.lane, width: placement.width, point: point,
            step: step, elapsed: now - placement.bullet.time, duration: placement.duration,
            size: size),
          extent.intersects(rect)
        else { continue }
        add(placement.bullet)
      }
      for index in plan.effects(at: now) {
        let bullet = effects[index]
        guard !extra.contains(where: { $0.0.bullet == bullet }), let special = bullet.special,
          now - bullet.time < special.duration, special.frame(now - bullet.time).opacity > 0
        else { continue }
        add(bullet)
      }
      for (pick, time) in extra {
        if let current = shifted(pick, at: time, point: nil), extent.intersects(current.rect) {
          add(current.bullet)
        }
      }
      return fixed + scrolling + advanced
    }
    inspector.locate = { [weak inspector] location in
      let now = engine?.currentTime().seconds ?? fallback
      guard now.isFinite else { return nil }
      let extra = inspector?.pauseClock.visible(at: now) ?? []
      for (pick, time) in extra.reversed() {
        if let hit = shifted(pick, at: time, point: location) { return hit }
      }
      for index in plan.regular(at: now).reversed() {
        if !extra.contains(where: { $0.0.bullet == bars[index].bullet }),
          let hit = rowPick(index, at: now, point: location)
        {
          return hit
        }
      }
      for index in plan.effects(at: now).reversed() {
        if !extra.contains(where: { $0.0.bullet == effects[index] }),
          let hit = effectPick(index, at: now, point: location)
        {
          return hit
        }
      }
      return nil
    }
  }
}

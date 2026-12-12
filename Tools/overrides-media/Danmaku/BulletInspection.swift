// Split from LiLite Sources/PiliNative/Danmaku/BulletInspection.swift: BulletPick (3-12), BulletInspector (13-28), BulletLikes (49-64) and BiliAPI bullet service (65-84); tap-surface representable and report/pin views stay in the app layer.
import Combine
import Foundation
import UIKit

struct BulletPick: Identifiable, Equatable {
  static func ==(lhs:Self,rhs:Self)->Bool{lhs.bullet==rhs.bullet}
  let index:Int, sample:Double, duration:Double
  let id = UUID()
  let bullet: Bullet, rect: CGRect, text: String
  init(index:Int = -1,sample:Double = 0,duration:Double = 0,bullet:Bullet,rect:CGRect,text:String){
    self.index=index;self.sample=sample;self.duration=duration
    self.bullet=bullet;self.rect=rect;self.text=text
  }
}
@MainActor final class BulletInspector: ObservableObject {
  var locate: ((CGPoint) -> BulletPick?)?
  var snapshot:(()->[Bullet])?
  var playhead:(()->Double)?
  private(set) var pauseClock=BulletPauseClock<BulletPick>()
  @Published var pick: BulletPick? {
    didSet {
      guard let now=playhead?(),now.isFinite else{pauseClock = .init();return}
      if let pick {pauseClock.hold(pick,start:pick.bullet.time,duration:pick.duration,sample:pick.sample,at:now)}
      else{pauseClock.release(at:now)}
    }
  }
  func clearTimeline() {pick=nil;pauseClock = .init()}
  func select(_ point: CGPoint) { pick = locate?(point) }
}
/// Only the visible text is a target. Taps elsewhere reach the AVKit controller.

@MainActor final class BulletLikes: ObservableObject {
  static let shared = BulletLikes()
  struct Key: Hashable { let uid: String, cid: Int64, id: Int64 }
  @Published private(set) var ids = Set<Key>()
  @Published private(set) var totals=[Key:Int]()
  func count(_ bullet:Bullet,cid:Int64,owner:String?)->Int {
    guard let owner,let id=bullet.entryID else{return max(0,bullet.likes ?? 0)}
    return totals[.init(uid:owner,cid:cid,id:id)] ?? max(0,bullet.likes ?? 0)
  }
  func record(_ key:Key,receipt:BulletVoteReceipt,initial:Int){
    if totals.count>4096{totals.removeAll();ids.removeAll()}
    let old=ids.contains(key)
    totals[key]=receipt.count(totals[key] ?? max(0,initial),wasLiked:old)
    if receipt.liked{ids.insert(key)}else{ids.remove(key)}
  }
}
extension BiliAPI {
  func bulletLike(id: Int64, cid: Int64, on: Bool, uid: String) async throws ->BulletVoteReceipt {
    do{try await submit(
      "/x/v2/dm/thumbup/add",
      ["oid": String(cid), "dmid": String(id), "op": on ? "1" : "2", "platform": "web_player"],
      expectedAccount: uid)
      return .applied(on)
    }catch let e as ServiceError{if let code=e.code,[65006,65004].contains(code){return try BulletVoteReceipt.reconcile(code,requested:on)};throw e}
  }
  func bulletReport(id: Int64, cid: Int64, reason: Int, body: String, block: Bool, uid: String)
    async throws
  {
    var f = [
      "cid": String(cid), "originCid": String(cid), "dmid": String(id), "reason": String(reason),
      "block": block ? "true" : "false","polaris_app_id":"100","polaris_platform":"5","spmid":"333.788.0.0","from_spmid":"333.788.0.0","statistics":#"{"appId":100,"platform":5,"abtest":"","version":""}"#,
    ]
    if !body.isEmpty { f["content"] = body }
    try BulletComplaintReceipt.verify(await submitResponse("/x/dm/report/add", f, expectedAccount: uid))
  }
}

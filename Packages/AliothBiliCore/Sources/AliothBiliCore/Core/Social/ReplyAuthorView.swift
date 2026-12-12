// Split from LiLite Sources/PiliNative/Social/ReplyAuthorView.swift lines 4-35: ReplyAuthor.init(row:) mapping only; avatar/label views stay in the app layer.
import Foundation
import AliothWire

extension ReplyAuthor {
  init(row: ReplyGateway.Row) {
    let old = row.member
    let new = row.memberV2
    let garb = new.garb
    func either(_ a: String, _ b: String) -> String { a.isEmpty ? b : a }
    let verify = new.hasOfficial ? new.official.verifyType : old.officialVerifyType
    let cardImage = either(garb.cardImage, old.garbCardImage)
    self.init(
      name: either(new.basic.name, old.name), avatar: either(new.basic.face, old.face),
      badge: (new.hasOfficial || row.hasMember) && verify >= 0
        ? .init(type: Int(verify), desc: nil) : nil,
      pendant: either(garb.pendantImage, old.garbPendantImage),
      vipStatus: Int(new.hasVip ? new.vip.status : old.vipStatus),
      vipType: Int(new.hasVip ? new.vip.type : old.vipType),
      card: cardImage.isEmpty
        ? nil
        : .init(
          image: cardImage, number: either(garb.cardNumber, old.garbCardNumber),
          prefix: garb.fanNumPrefix, color: either(garb.cardFanColor, old.garbCardFanColor),
          gradient: garb.hasFanNumColorFormat
            ? .init(start: garb.fanNumColorFormat.startPoint, end: garb.fanNumColorFormat.endPoint,
              colors: garb.fanNumColorFormat.colors, stops: garb.fanNumColorFormat.gradients)
            : nil))
    if row.hasMember { level = Int(old.level); senior = old.isSeniorMember == 1 }
    if old.fansMedalLevel > 0 && !old.fansMedalName.isEmpty {
      medal = .init(name: old.fansMedalName, level: old.fansMedalLevel,
        background: old.fansMedalColor, foreground: old.fansMedalColorName)
    }
  }
}


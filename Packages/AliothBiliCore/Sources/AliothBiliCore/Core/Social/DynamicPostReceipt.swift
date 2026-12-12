// Split from LiLite Sources/PiliNative/Social/DynamicPostReceipt.swift lines 3-9: receipt model only; result view stays in the app layer.
import Foundation

struct DynamicPostReceipt: Identifiable {
  let id = UUID()
  let serverID: String?, uid: String
  let scheduled: Date?, privateOnly: Bool, repost: Bool
  var comment: String? = nil
  var verify = false
}

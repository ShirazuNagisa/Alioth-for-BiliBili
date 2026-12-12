// Split from LiLite Sources/PiliNative/Settings/WebBackup.swift lines 6-48: DAVSecrets keychain helpers only; WebBackup view stays in the app layer.
import CryptoKit
import Foundation
import Security

enum DAVSecrets {
  static func query(_ location: DAVLocation, user: String) -> [String: Any] {
    [
      kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: "PiliNative.WebDAV",
      kSecAttrAccount as String: location.base.absoluteString + "\n" + user,
    ]
  }
  static func password(_ location: DAVLocation, user: String) -> String {
    (try? readPassword(location, user: user)) ?? ""
  }
  static func readPassword(_ location: DAVLocation, user: String) throws -> String {
    var q = query(location, user: user)
    q[kSecReturnData as String] = true
    q[kSecMatchLimit as String] = kSecMatchLimitOne
    var item: CFTypeRef?
    let status = SecItemCopyMatching(q as CFDictionary, &item)
    if status == errSecItemNotFound { return "" }
    guard status == errSecSuccess, let d = item as? Data else {
      throw ServiceError("无法读取 WebDAV 密码")
    }
    return String(decoding: d, as: UTF8.self)
  }
  static func save(_ password: String, location: DAVLocation, user: String) throws {
    let q = query(location, user: user)
    let result: OSStatus
    if password.isEmpty {
      result = SecItemDelete(q as CFDictionary)
      if result == errSecItemNotFound { return }
    } else {
      let data = Data(password.utf8)
      let r = SecItemUpdate(q as CFDictionary, [kSecValueData as String: data] as CFDictionary)
      if r == errSecItemNotFound {
        var a = q
        a[kSecValueData as String] = data
        a[kSecAttrAccessible as String] = kSecAttrAccessibleWhenUnlockedThisDeviceOnly
        result = SecItemAdd(a as CFDictionary, nil)
      } else {
        result = r
      }
    }
    guard result == errSecSuccess else { throw ServiceError("未能保存 WebDAV 密码") }
  }
}

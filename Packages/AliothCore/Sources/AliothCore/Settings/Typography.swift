// Split from LiLite Sources/PiliNative/Settings/Typography.swift lines 109-182: CustomTypefaces font-pack service (TypographyPanel/DisplayPanel views stay in the app layer). UIKit font-availability checks replaced by a CTFont PostScript-name check so the backend stays UIKit-free.
import CoreText
import CryptoKit
import Foundation

enum CustomTypefaces {
  /// Availability check without UIKit: the created font keeps the requested
  /// PostScript name only when the face is actually available.
  private static func usable(_ name: String) -> Bool {
    (CTFontCopyPostScriptName(CTFontCreateWithName(name as CFString, 16, nil)) as String) == name
  }
  static func directory() throws -> URL {
    let path = try FileManager.default.url(
      for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true
    ).appendingPathComponent("Fonts", isDirectory: true)
    try FileManager.default.createDirectory(at: path, withIntermediateDirectories: true)
    return path
  }
  static func register(_ url: URL) throws -> [String] {
    let descriptors =
      CTFontManagerCreateFontDescriptorsFromURL(url as CFURL) as? [CTFontDescriptor] ?? []
    guard !descriptors.isEmpty else { throw ServiceError("文件不包含可用字体") }
    let names = descriptors.compactMap {
      CTFontDescriptorCopyAttribute($0, kCTFontNameAttribute) as? String
    }
    if let n = names.first, !usable(n) {
      var e: Unmanaged<CFError>?
      guard CTFontManagerRegisterFontsForURL(url as CFURL, .process, &e) else {
        if let e { throw e.takeRetainedValue() as Error }
        throw ServiceError("字体注册失败")
      }
    }
    let usableNames = names.filter(usable)
    guard !usableNames.isEmpty else { throw ServiceError("字体不可用") }
    return usableNames
  }
  static func restore(_ c: TypefaceChoice) {
    guard !c.file.isEmpty, (try? c.validate()) != nil, let d = try? directory() else { return }
    _ = try? register(d.appendingPathComponent(c.file))
  }
  static func inventory() throws -> [String:String] {
    let local = try directory()
    var result: [String:String] = [:]
    for u in try FileManager.default.contentsOfDirectory(at:local,includingPropertiesForKeys:[.isRegularFileKey,.isSymbolicLinkKey], options:[.skipsHiddenFiles]) {
      guard u.lastPathComponent.range(of:"^[0-9a-f]{64}\\.(ttc|otf|ttf)$",options:.regularExpression) != nil,
        let v = try? u.resourceValues(forKeys:[.isRegularFileKey,.isSymbolicLinkKey]),v.isRegularFile == true,v.isSymbolicLink != true,
        let names=try? register(u) else {continue}
      for n in names {result[n]=u.lastPathComponent}
    }
    return result
  }
  static func importFile(_ url: URL) throws -> (file: String, names: [String]) {
    let access = url.startAccessingSecurityScopedResource()
    defer { if access { url.stopAccessingSecurityScopedResource() } }
    let ext = url.pathExtension.lowercased()
    guard ["ttf", "ttc", "otf"].contains(ext),
      let size = try url.resourceValues(forKeys: [.fileSizeKey]).fileSize, size > 0,
      size <= 64 * 1024 * 1024
    else { throw ServiceError("请选择不超过 64 MB 的 TTF、TTC 或 OTF 字体") }
    let bytes = try Data(contentsOf: url, options: .mappedIfSafe)
    return try importBytes(bytes, ext: ext)
  }
  static func packURL(_ bytes: Data, ext: String) throws -> URL {
    guard ["ttf","ttc","otf"].contains(ext) else { throw ServiceError("字体格式无效") }
    let name = SHA256.hash(data: bytes).map { String(format: "%02x", $0) }.joined() + "." + ext
    return try directory().appendingPathComponent(name)
  }
  static func removePackFont(_ url: URL) throws {
    CTFontManagerUnregisterFontsForURL(url as CFURL, .process, nil)
    try FileManager.default.removeItem(at: url)
  }
  static func importBytes(_ bytes: Data, ext: String) throws -> (file: String, names: [String]) {
    guard !bytes.isEmpty, bytes.count <= 64 * 1024 * 1024, ["ttf", "ttc", "otf"].contains(ext)
    else { throw ServiceError("字体文件无效") }
    let filename = SHA256.hash(data: bytes).map { String(format: "%02x", $0) }.joined() + "." + ext
    let saved = try directory().appendingPathComponent(filename)
    let existed = FileManager.default.fileExists(atPath: saved.path)
    if !existed { try bytes.write(to: saved, options: .atomic) }
    do { return (filename, try register(saved)) } catch {
      if !existed { try? FileManager.default.removeItem(at: saved) }
      throw error
    }
  }
}

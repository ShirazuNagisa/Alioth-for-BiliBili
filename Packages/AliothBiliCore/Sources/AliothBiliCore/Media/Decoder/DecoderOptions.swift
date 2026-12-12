// Split from LiLite Sources/PiliNative/Decoder/DecoderOptions.swift lines 5-41: DecoderOptions routing; DecoderSettings view stays in the app layer.
import AVFoundation
import Foundation
import VideoToolbox

enum DecoderOptions {
  static func systemPlays(_ s: DashStream) -> Bool {
    let c = s.codecs
    guard !c.isEmpty,
      c.utf8.allSatisfy({
        (48...57).contains($0) || (65...90).contains($0) || (97...122).contains($0) || $0 == 45
          || $0 == 46
      })
    else { return false }
    return c.lowercased().hasPrefix("avc1")
      || AVURLAsset.isPlayableExtendedMIMEType("video/mp4; codecs=\"" + c + "\"")
  }
  static func routes(_ s: DashStream) -> [NativeVideoRoute] {
    let family = s.codecs.lowercased()
    let codec: CMVideoCodecType?
    if family.hasPrefix("avc1") || family.hasPrefix("avc3") {
      codec = kCMVideoCodecType_H264
    } else if family.hasPrefix("hvc1") || family.hasPrefix("hev1") || family.hasPrefix("dvh1")
      || family.hasPrefix("dvhe")
    {
      codec = kCMVideoCodecType_HEVC
    } else if family.hasPrefix("av01") {
      codec = kCMVideoCodecType_AV1
    } else if family.hasPrefix("vp09") || family.hasPrefix("vp9") {
      codec = kCMVideoCodecType_VP9
    } else {
      codec = nil
    }
    let convertible = codec != nil && !family.hasPrefix("dv") && ![126, 129].contains(s.id)
    return DecoderPreference.routes(
      native: systemPlays(s), hardware: codec.map(VTIsHardwareDecodeSupported) ?? false,
      converts: convertible,
      enabled: UserDefaults.standard.object(forKey: DecoderPreference.enabledKey) as? Bool ?? true,
      settings: UserDefaults.standard.string(forKey: DecoderPreference.listKey) ?? "auto")
  }
}


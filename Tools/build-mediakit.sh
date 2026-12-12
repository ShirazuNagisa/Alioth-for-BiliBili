#!/usr/bin/env bash
# Builds FFmpeg / libass / mpv (+deps) for iphoneos + iphonesimulator and merges them
# into Packages/MediaKit/Vendor/PiliMediaVendor.xcframework (recipe adapted from
# upstream LiLite build.sh / MediaKit scripts).
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
export PATH="$HOME/.local/alioth-tools/bin:$HOME/.local/bin:$PATH"
PY="$HOME/.local/alioth-tools/bin/python"
MK="$ROOT/Packages/MediaKit"
export PILI_MPV_JOBS=${PILI_MPV_JOBS:-$(sysctl -n hw.ncpu)}
vendor="$MK/Vendor"
mkdir -p "$vendor/include"
for media in ios iossim; do
  sdkname=iphoneos; [[ $media == iossim ]] && sdkname=iphonesimulator
  echo "===== MediaKit build: $media ($sdkname) ====="
  ffmpeg_prefix=$(bash "$MK/build-ffmpeg.sh" "$media")
  caption_prefix=$("$PY" "$MK/build-subtitles.py" "$media")
  mpv_prefix=$("$PY" "$MK/build-mpv.py" "$media")
  slice="$vendor/$sdkname"
  rm -rf "$slice"; mkdir -p "$slice"
  libs=()
  for prefix in "$ffmpeg_prefix" "$caption_prefix" "$mpv_prefix"; do
    rsync -a "$prefix/include/" "$vendor/include/"
    libs+=("$prefix"/lib/*.a)
  done
  libtool -static -no_warning_for_no_symbols -o "$slice/libPiliMediaVendor.a" "${libs[@]}"
  echo "slice done: $slice ($(du -h "$slice/libPiliMediaVendor.a" | cut -f1))"
done
rm -rf "$vendor/PiliMediaVendor.xcframework"
xcodebuild -create-xcframework \
  -library "$vendor/iphoneos/libPiliMediaVendor.a" \
  -library "$vendor/iphonesimulator/libPiliMediaVendor.a" \
  -output "$vendor/PiliMediaVendor.xcframework" >/dev/null
echo "MediaKit vendor ready: $vendor/PiliMediaVendor.xcframework"

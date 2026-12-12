# Alioth for BiliBili

原生 Swift、最低 **iOS 26** 的哔哩哔哩第三方客户端，支持 iPhone 与 iPad，
界面使用系统 Liquid Glass。后端与媒体内核来自 LiLite 的拆解重构
（`AliothBiliCore` v1.0.0），前端 UI 为全新原生实现。

## 结构

- `Packages/AliothBiliCore/` — 内核（单包单 target）：`Core/` 后端（网络/账号/API/模型/持久化）
  与 `Media/` 媒体内核（播放器/解码/弹幕/时钟/投屏/下载），由 `Tools/stage*.py`
  按清单从上游生成，混合文件的后端部分以 `Tools/overrides*` 手工拆分并标注来源。
- `Packages/AliothWire/` — Protobuf 消息与 gRPC 网关；`Packages/AliothArchive/` —
  数据包格式；`Packages/ColorKit/` — Material 动态配色；`Packages/MediaKit/` —
  FFmpeg/mpv/libass 的构建脚本与 C 桥接。
- `App/Alioth/` — SwiftUI 界面（发现、搜索、登录、视频、动态、直播、资料库、设置等）。
- 根目录为 XcodeGen 工程（`project.yml` 生成 `Alioth.xcodeproj`）。

## 构建

```sh
# 1. 构建 MediaKit 原生库（约半小时；需要 meson/ninja/jinja2 与 pkg-config）
Tools/build-mediakit.sh

# 2. 生成工程并构建（模拟器目的地必须用具体 arm64 设备名，vendor 只有 arm64 切片）
xcodegen generate
xcodebuild -project Alioth.xcodeproj -scheme Alioth \
  -destination 'platform=iOS Simulator,name=iPhone 17' build
```

注意：`Packages/MediaKit/Vendor/` 不入库，克隆后必须先跑第 1 步，
否则包解析会因缺失 xcframework 失败。

## 许可证

应用代码基于 LiLite 的拆解成果（PolyForm Noncommercial 1.0.0）。
第三方组件（mpv、FFmpeg、libass、SwiftProtobuf、ZIPFoundation 等）
遵循各自许可证。

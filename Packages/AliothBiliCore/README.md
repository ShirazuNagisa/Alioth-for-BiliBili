# AliothBiliCore

哔哩哔哩后端 + 媒体内核 v1.0.0，由 LiLite 拆解重构而来，单包单 target。

## 构建

```sh
# 前置：构建 MediaKit vendor（首次约半小时）
Tools/build-mediakit.sh

# 内核独立构建（arm64 模拟器目的地，vendor 只有 arm64 切片）
xcodebuild -scheme AliothBiliCore \
  -destination 'platform=iOS Simulator,name=iPhone 17' build
```

## 结构

- `Core/`：网络、账号、API 服务、模型、持久化（禁 SwiftUI import）
- `Media/`：播放引擎、解码、弹幕渲染面、时钟、投屏、离线下载、直播媒体

## 维护纪律

源码由 `Tools/stage.py` / `Tools/stage_media.py` 按清单从上游生成。
禁止手改源文件：改动落在清单与 `Tools/overrides*` 后 restage；
混合文件拆分件在文件头注明来源行号。最低系统 iOS 26。

依赖：AliothWire、AliothArchive、ColorKit、MediaKit（CLiveRemux/CMPV）。
上游基线：LiLite `753d9f78b828a66edfd90ff1d4690c4198b06bac`
（PolyForm Noncommercial 1.0.0；第三方组件见 App 内开源许可）。

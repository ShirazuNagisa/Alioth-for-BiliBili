import AliothDesignSystem
import SwiftUI

@main
struct AliothApp: App {
  /// 图片加载器（内核 `ArtworkStore` 的适配器）。整个 App 生命周期内只创建一次。
  @State private var artworkLoader = ArtworkLoaderAdapter()
  /// 账号状态（内核 `AccountJar` / `ProfileStore` 的适配器）。整个 App 只创建一次。
  @State private var account = AccountModel()
  /// 播放会话（唯一 `PlayerModel`）。详情页退出后仍继续播放，mini player 靠它显示。
  @State private var playback = PlaybackSession(service: PlaybackServiceAdapter())

  var body: some Scene {
    WindowGroup {
      RootTabView()
        // 环境键由 `AliothDesignSystem` 提供（`EnvironmentValues.artworkLoader`）。
        .environment(\.artworkLoader, artworkLoader)
        .environment(\.accountModel, account)
        .environment(\.playbackSession, playback)
        .task { await account.refresh() }
    }
  }
}

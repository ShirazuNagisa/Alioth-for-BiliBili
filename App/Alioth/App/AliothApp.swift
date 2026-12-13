import AliothDesignSystem
import SwiftUI

@main
struct AliothApp: App {
  /// 图片加载器（内核 `ArtworkStore` 的适配器）。整个 App 生命周期内只创建一次。
  @State private var artworkLoader = ArtworkLoaderAdapter()

  var body: some Scene {
    WindowGroup {
      RootTabView()
        // 环境键由 `AliothDesignSystem` 提供（`EnvironmentValues.artworkLoader`）。
        .environment(\.artworkLoader, artworkLoader)
    }
  }
}

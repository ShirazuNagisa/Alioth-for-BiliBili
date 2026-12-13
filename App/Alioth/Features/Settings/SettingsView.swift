import AliothDesignSystem
import SwiftUI

/// 设置页。当前只有「迷你播放器」开关，后续阶段的设置项继续往这里加。
struct SettingsView: View {
  @Environment(\.playbackSession) private var playback

  var body: some View {
    Form {
      Section {
        Toggle("迷你播放器", isOn: miniPlayerBinding)
      } footer: {
        Text("开启后，退出播放页会继续播放并收进底部迷你播放器；关闭后，退出时收回到进入位置并停止播放。")
      }
    }
    .navigationTitle("设置")
    .navigationBarTitleDisplayMode(.inline)
  }

  private var miniPlayerBinding: Binding<Bool> {
    Binding(
      get: { playback?.miniPlayerEnabled ?? MiniPlayerSettings.isEnabledByDefault },
      set: { playback?.setMiniPlayerEnabled($0) })
  }
}

#Preview {
  NavigationStack {
    SettingsView()
  }
  .environment(
    \.playbackSession,
    PlaybackSession(service: PreviewPlaybackService())
  )
}

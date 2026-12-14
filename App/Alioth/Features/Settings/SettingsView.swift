import AliothDesignSystem
import SwiftUI

/// 设置页：播放、弹幕、存储与关于。
///
/// 所有开关都直接写 `UserDefaults`（播放器 / 弹幕叠加层读同一份值），没有「保存」按钮。
struct SettingsView: View {
  @Environment(\.playbackSession) private var playback
  @Bindable private var danmaku = DanmakuPreferences.shared

  @State private var showsDanmakuSettings = false
  @State private var confirmsClearCache = false
  @State private var cacheMessage: String?

  var body: some View {
    Form {
      playbackSection
      danmakuSection
      storageSection
      aboutSection
    }
    .navigationTitle("设置")
    .navigationBarTitleDisplayMode(.inline)
    .sheet(isPresented: $showsDanmakuSettings) {
      DanmakuSettingsView(preferences: danmaku)
    }
    .confirmationDialog("清除图片缓存", isPresented: $confirmsClearCache, titleVisibility: .visible) {
      Button("清除", role: .destructive) {
        Task {
          await ArtworkStore.shared.clear()
          cacheMessage = "图片缓存已清除"
        }
      }
      Button("取消", role: .cancel) {}
    } message: {
      Text("只清除已下载的封面与头像，不会影响账号、播放记录或下载内容。")
    }
    .alert("已清除", isPresented: cacheMessageBinding) {
      Button("好", role: .cancel) { cacheMessage = nil }
    } message: {
      Text(cacheMessage ?? "")
    }
  }

  // MARK: - 播放

  private var playbackSection: some View {
    Section {
      Toggle("迷你播放器", isOn: miniPlayerBinding)
    } header: {
      Text("播放")
    } footer: {
      Text("开启后，退出播放页会继续播放并收进底部迷你播放器；关闭后，退出时收回到进入位置并停止播放。")
    }
  }

  private var miniPlayerBinding: Binding<Bool> {
    Binding(
      get: { playback?.miniPlayerEnabled ?? MiniPlayerSettings.isEnabledByDefault },
      set: { playback?.setMiniPlayerEnabled($0) })
  }

  // MARK: - 弹幕

  private var danmakuSection: some View {
    Section {
      Toggle("弹幕", isOn: $danmaku.isEnabled)
      Button {
        showsDanmakuSettings = true
      } label: {
        LabeledContent("弹幕设置") {
          Image(systemName: "chevron.right")
            .font(.footnote.weight(.semibold))
            .foregroundStyle(.tertiary)
        }
      }
      .buttonStyle(.plain)
    } header: {
      Text("弹幕")
    } footer: {
      Text("关闭后，播放器不再拉取或显示弹幕；显示区域、字号与屏蔽词在弹幕设置里调整。")
    }
  }

  // MARK: - 存储

  private var storageSection: some View {
    Section {
      Button("清除图片缓存") { confirmsClearCache = true }
    } header: {
      Text("存储")
    } footer: {
      Text("封面和头像会按需重新下载。")
    }
  }

  // MARK: - 关于

  private var aboutSection: some View {
    Section {
      LabeledContent("Alioth") {
        Text(verbatim: appVersion)
      }
      LabeledContent("哔哩哔哩客户端") {
        Text("非官方第三方客户端")
      }
    } header: {
      Text("关于")
    } footer: {
      Text("所有内容版权归哔哩哔哩及原作者所有。")
    }
  }

  private var appVersion: String {
    let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString")
      as? String ?? "开发构建"
    let build = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String
    guard let build, !build.isEmpty, build != version else { return version }
    return "\(version) (\(build))"
  }

  private var cacheMessageBinding: Binding<Bool> {
    Binding(
      get: { cacheMessage != nil },
      set: { if !$0 { cacheMessage = nil } })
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

import AliothDesignSystem
import SwiftUI
import UIKit

/// 番剧 / 影视选集的播放页。
///
/// 与视频详情共用 `PlaybackSession` / `PlayerStage` / 全屏宿主；`fullScreenCover`
/// 退出时停止会话（选集暂不挂 mini player）。
struct EpisodePlayerView: View {
  let episode: PlaybackEpisode
  let session: PlaybackSession

  @Environment(\.dismiss) private var dismiss
  @Environment(\.activeRootTab) private var activeTab
  @State private var model: VideoPlayerViewModel

  init(episode: PlaybackEpisode, session: PlaybackSession) {
    self.episode = episode
    self.session = session
    _model = State(initialValue: VideoPlayerViewModel(session: session))
  }

  var body: some View {
    NavigationStack {
      VStack(spacing: 0) {
        PlayerStage(model: model, title: episode.title, isFullscreen: false) {
          if model.isFullscreen {
            model.exitFullscreen()
          } else {
            model.enterFullscreen(fromRotation: false)
          }
        }
        .aspectRatio(Sizing.coverAspectRatio, contentMode: .fit)
        .frame(maxWidth: .infinity)
        .background(
          PlayerFullscreenPresenter(isPresented: model.isFullscreen) {
            AnyView(PlayerFullscreenView(model: model, title: episode.title))
          }
          .allowsHitTesting(false)
        )

        ScrollView {
          VStack(alignment: .leading, spacing: Spacing.l) {
            if let season = episode.seasonTitle, !season.isEmpty {
              Text(verbatim: season)
                .font(.headline)
                .foregroundStyle(.secondary)
            }
            Text(verbatim: episode.title)
              .font(.title3.weight(.semibold))
            Text("选集播放")
              .font(.footnote)
              .foregroundStyle(.secondary)
          }
          .frame(maxWidth: .infinity, alignment: .leading)
          .padding(Spacing.l)
        }
      }
      .background(Color(uiColor: .systemBackground))
      .navigationTitle(episode.title)
      .navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarItem(placement: .topBarTrailing) {
          Button("关闭") { dismiss() }
        }
      }
      .task { await model.loadEpisode(episode, from: activeTab) }
      .onAppear {
        UIDevice.current.beginGeneratingDeviceOrientationNotifications()
        session.setDetailVisible(true)
      }
      .onDisappear {
        UIDevice.current.endGeneratingDeviceOrientationNotifications()
        // 全屏宿主盖上来时本视图也会收到 onDisappear；只在真正退出选集页时停止。
        if !model.isFullscreen {
          session.setDetailVisible(false)
          model.teardown()
          session.stop()
        }
      }
      .onReceive(
        NotificationCenter.default.publisher(for: UIDevice.orientationDidChangeNotification)
      ) { _ in
        model.handleDeviceOrientation(UIDevice.current.orientation)
      }
    }
  }
}

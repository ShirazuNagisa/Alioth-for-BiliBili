import SwiftUI
import UIKit

/// Recommended feed backed by the extracted FeedModel (guest-capable).
struct DiscoverView: View {
  @State private var feed = FeedModel()
  @State private var started = false
  @State private var stack: [Route] = []
  private enum Route: Hashable {
    case info(Video)
    case player(Video)
  }

  private let columns = [GridItem(.adaptive(minimum: 168), spacing: 20)]

  var body: some View {
    NavigationStack(path: $stack) {
    ScrollView {
      LazyVGrid(columns: columns, spacing: 20) {
        ForEach(feed.videos) { video in
          NavigationLink(value: Route.info(video)) {
            VideoCard(video: video)
          }
          .buttonStyle(.plain)
          .onAppear { loadMoreIfNeeded(current: video) }
        }
      }
      .padding(20)
      if feed.busy {
        ProgressView().padding()
      } else if feed.finished && !feed.videos.isEmpty {
        Text("没有更多了").font(.footnote).foregroundStyle(.secondary).padding()
      }
    }
    .navigationBarTitle("发现")
    .toolbar {
      ToolbarItem(placement: .topBarTrailing) {
        Menu {
          NavigationLink { SearchView() } label: {
            Label("搜索", systemImage: "magnifyingglass")
          }
          NavigationLink { RankingsView() } label: {
            Label("排行", systemImage: "chart.bar")
          }
        } label: {
          Label("发现", systemImage: "ellipsis.circle")
        }
      }
    }
    .refreshable { await feed.load(.recommended, reset: true) }
    .task {
      guard !started else { return }
      started = true
      let bounds = UIScreen.main.nativeBounds.size
      feed.screenEdges = (Int(min(bounds.width, bounds.height)), Int(max(bounds.width, bounds.height)))
      await feed.load(.recommended, reset: true)
      #if DEBUG
      if UserDefaults.standard.bool(forKey: "alioth.openPlayer"),
        let first = feed.videos.first
      {
        stack = [.player(first)]
      }
      #endif
    }
    .overlay {
      if feed.videos.isEmpty && !feed.busy {
        ContentUnavailableView {
          Label("无法加载推荐", systemImage: "wifi.exclamationmark")
        } description: {
          if let error = feed.error { Text(error) }
        } actions: {
          Button("重试", systemImage: "arrow.clockwise") {
            Task { await feed.load(.recommended, reset: true) }
          }
          .buttonStyle(.glassProminent)
        }
      }
    }
    .navigationDestination(for: Route.self) { route in
      switch route {
      case .info(let video): VideoInfoView(video: video)
      case .player(let video): PlayerView(video: video)
      }
    }
    }
  }

  private func loadMoreIfNeeded(current: Video) {
    guard let last = feed.videos.last, last.id == current.id,
      feed.autoCursor != nil, !feed.busy, !feed.finished
    else { return }
    Task { await feed.load(.recommended, reset: false) }
  }
}

private struct VideoCard: View {
  let video: Video

  var body: some View {
    VStack(alignment: .leading, spacing: 8) {
      RemoteImage(url: httpsURL(video.pic ?? ""), pixels: 640)
        .aspectRatio(16 / 9, contentMode: .fit)
        .clipShape(.rect(cornerRadius: 14))
      Text(video.title)
        .font(.subheadline.weight(.medium))
        .lineLimit(2)
        .frame(maxWidth: .infinity, alignment: .leading)
      HStack(spacing: 6) {
        if let owner = video.owner?.name {
          Text(owner).lineLimit(1)
        }
        Spacer(minLength: 4)
        Text(MediaStats.line(views: video.stat?.view, danmaku: video.stat?.danmaku))
          .lineLimit(1)
      }
      .font(.caption)
      .foregroundStyle(.secondary)
    }
  }
}

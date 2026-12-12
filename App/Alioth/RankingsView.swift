import SwiftUI

/// Rankings + curated popular editions over the extracted services.
struct RankingsView: View {
  @EnvironmentObject private var accounts: AccountContext
  @State private var curated: [Video] = []
  @State private var popular: [Video] = []
  @State private var busy = false
  @State private var started = false

  private let columns = [GridItem(.adaptive(minimum: 168), spacing: 20)]

  var body: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: 14) {
        if !curated.isEmpty {
          Text("精选").font(.headline).padding(.horizontal, 20)
          LazyVGrid(columns: columns, spacing: 20) {
            ForEach(curated) { video in
              card(video)
            }
          }
          .padding(.horizontal, 20)
        }
        Text("热门").font(.headline).padding(.horizontal, 20)
        LazyVGrid(columns: columns, spacing: 20) {
          ForEach(popular) { video in
            card(video)
              .onAppear { loadMoreIfNeeded(current: video) }
          }
        }
        .padding(.horizontal, 20)
        if busy { ProgressView().frame(maxWidth: .infinity).padding() }
      }
      .padding(.vertical, 16)
    }
    .navigationTitle("排行")
    .task {
      guard !started else { return }
      started = true
      await load()
    }
  }

  @ViewBuilder
  private func card(_ video: Video) -> some View {
    NavigationLink { VideoInfoView(video: video) } label: {
      VStack(alignment: .leading, spacing: 8) {
        RemoteImage(url: httpsURL(video.pic), pixels: 640)
          .aspectRatio(16 / 9, contentMode: .fit)
          .clipShape(.rect(cornerRadius: 14))
        Text(video.title).font(.subheadline.weight(.medium)).lineLimit(2)
          .frame(maxWidth: .infinity, alignment: .leading)
        Text(MediaStats.line(views: video.stat?.view, danmaku: video.stat?.danmaku))
          .font(.caption).foregroundStyle(.secondary)
      }
    }
    .buttonStyle(.plain)
  }

  private func load() async {
    let owner = accounts.state.active ?? ""
    curated = (try? await BiliAPI.shared.curatedEdition(nil, page: 1, owner: owner).list) ?? []
    popular = (try? await BiliAPI.shared.popular(1).items) ?? []
  }

  private func loadMoreIfNeeded(current: Video) {
    guard let last = popular.last, last.id == current.id, !busy else { return }
    busy = true
    Task {
      defer { busy = false }
      let nextPage = popular.count / 20 + 1
      if let page = try? await BiliAPI.shared.popular(nextPage) {
        popular += page.items
      }
    }
  }
}

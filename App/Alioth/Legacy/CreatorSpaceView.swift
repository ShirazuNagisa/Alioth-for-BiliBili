import SwiftUI

/// Creator space (uploads) over CreatorArchiveCatalog.
struct CreatorSpaceView: View {
  let mid: Int64
  var name: String?
  var face: String?

  @State private var videos: [Video] = []
  @State private var page = 1
  @State private var busy = false
  @State private var error: String?
  @State private var started = false

  private let columns = [GridItem(.adaptive(minimum: 168), spacing: 20)]

  var body: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: 16) {
        HStack(spacing: 14) {
          RemoteImage(url: face.flatMap(httpsURL), pixels: 256)
            .frame(width: 72, height: 72)
            .clipShape(.circle)
          VStack(alignment: .leading, spacing: 4) {
            Text(name ?? "UP 主").font(.title3.weight(.semibold))
            Text("UID \(mid)").font(.footnote).foregroundStyle(.secondary)
          }
        }
        .padding(.horizontal, 20)

        LazyVGrid(columns: columns, spacing: 20) {
          ForEach(videos) { video in
            NavigationLink { VideoInfoView(video: video) } label: {
              VStack(alignment: .leading, spacing: 8) {
                RemoteImage(url: httpsURL(video.pic), pixels: 640)
                  .aspectRatio(16 / 9, contentMode: .fit)
                  .clipShape(.rect(cornerRadius: 12))
                Text(video.title).font(.subheadline.weight(.medium)).lineLimit(2)
                  .frame(maxWidth: .infinity, alignment: .leading)
                Text(MediaStats.line(views: video.stat?.view, danmaku: video.stat?.danmaku))
                  .font(.caption).foregroundStyle(.secondary)
              }
            }
            .buttonStyle(.plain)
            .onAppear { loadMoreIfNeeded(current: video) }
          }
        }
        .padding(.horizontal, 20)
        if busy { ProgressView().frame(maxWidth: .infinity).padding() }
      }
      .padding(.vertical, 16)
    }
    .navigationTitle("空间")
    .navigationBarTitleDisplayMode(.inline)
    .task {
      guard !started else { return }
      started = true
      await load(reset: true)
    }
    .alert("加载失败", isPresented: Binding(get: { error != nil }, set: { if !$0 { error = nil } })) {
      Button("好") {}
    } message: {
      Text(error ?? "")
    }
  }

  private func load(reset: Bool) async {
    guard !busy else { return }
    busy = true
    defer { busy = false }
    do {
      let state = try await AccountJar.shared.state()
      let scope = CreatorArchiveScope(
        source: .uploads(mid), title: name ?? "", order: "pubdate", reverse: false,
        tid: 0, special: nil, term: "", owners: .init(state))
      let result = try await CreatorArchiveCatalog.page(scope, reset ? 1 : page + 1)
      if reset { videos = result.videos } else { videos += result.videos }
      if result.more { page = (reset ? 1 : page + 1) }
      error = nil
    } catch {
      self.error = error.localizedDescription
    }
  }

  private func loadMoreIfNeeded(current: Video) {
    guard let last = videos.last, last.id == current.id, !busy else { return }
    Task { await load(reset: false) }
  }
}

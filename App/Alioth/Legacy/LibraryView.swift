import SwiftUI

/// Personal library: favorites / history / later / subscriptions over the extracted shelf APIs.
struct LibraryView: View {
  @EnvironmentObject private var accounts: AccountContext
  @State private var section: MineSection
  @State private var folders: [Folder] = []
  @State private var items: [ProfileShelfItem] = []
  @State private var next: String?
  @State private var busy = false
  @State private var error: String?
  @State private var started = false

  init(section: MineSection = .favorite) {
    _section = State(initialValue: section)
  }

  private var uid: String? { accounts.state.active }

  var body: some View {
    VStack(spacing: 0) {
      Picker("分区", selection: $section) {
        ForEach(MineSection.allCases) { Text($0.label).tag($0) }
      }
      .pickerStyle(.segmented)
      .padding(.horizontal)
      .onChange(of: section) { _, _ in
        Task { await load(reset: true) }
      }

      content
    }
    .navigationTitle("我的资料库")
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

  @ViewBuilder
  private var content: some View {
    if uid == nil {
      ContentUnavailableView("需要登录", systemImage: "person.crop.circle.badge.exclamationmark", description: Text("登录后可查看自己的收藏、历史与订阅。"))
    } else if section == .favorite {
      favoriteList
    } else {
      shelfList
    }
  }

  private var favoriteList: some View {
    List {
      ForEach(folders) { folder in
        NavigationLink { FavoriteFolderView(folder: folder) } label: {
          HStack {
            RemoteImage(url: folderCover(folder), pixels: 256)
              .frame(width: 72, height: 72)
              .clipShape(.rect(cornerRadius: 10))
            VStack(alignment: .leading, spacing: 4) {
              Text(folder.title).font(.subheadline.weight(.medium)).lineLimit(1)
              if let count = folder.media_count {
                Text("\(count) 个内容").font(.caption).foregroundStyle(.secondary)
              }
            }
          }
        }
      }
      if busy { ProgressView().frame(maxWidth: .infinity) }
    }
    .refreshable { await load(reset: true) }
  }

  private var shelfList: some View {
    List {
      ForEach(items) { item in
        row(item)
          .onAppear { loadMoreIfNeeded(current: item) }
      }
      if busy { ProgressView().frame(maxWidth: .infinity) }
    }
    .refreshable { await load(reset: true) }
  }

  @ViewBuilder
  private func row(_ item: ProfileShelfItem) -> some View {
    HStack(spacing: 12) {
      RemoteImage(url: item.cover, pixels: 480)
        .frame(width: 120, height: 68)
        .clipShape(.rect(cornerRadius: 10))
      VStack(alignment: .leading, spacing: 4) {
        Text(item.title).font(.subheadline.weight(.medium)).lineLimit(2)
        if let caption = item.caption, !caption.isEmpty {
          Text(caption).font(.caption).foregroundStyle(.secondary).lineLimit(1)
        }
      }
    }
    .padding(.vertical, 4)
  }

  private func folderCover(_ folder: Folder) -> URL? {
    httpsURL(folder.cover ?? "")
  }

  private func load(reset: Bool) async {
    guard let uid, !busy else { return }
    busy = true
    defer { busy = false }
    do {
      if section == .favorite {
        folders = try await BiliAPI.shared.folders(uid: uid, expectedAccount: uid)
      } else {
        let page = try await BiliAPI.shared.profileShelf(
          section, uid: uid, cursor: reset ? nil : next)
        if reset { items = page.items } else { items += page.items }
        next = page.next
      }
      error = nil
    } catch {
      self.error = error.localizedDescription
    }
  }

  private func loadMoreIfNeeded(current: ProfileShelfItem) {
    guard section != .favorite, let last = items.last, last.id == current.id,
      next != nil, !busy
    else { return }
    Task { await load(reset: false) }
  }
}

/// One favorite folder's media pages.
private struct FavoriteFolderView: View {
  let folder: Folder
  @EnvironmentObject private var accounts: AccountContext
  @State private var items: [FavoriteMedia] = []
  @State private var next: String?
  @State private var busy = false
  @State private var started = false
  @State private var error: String?

  var body: some View {
    List {
      ForEach(items) { item in
        NavigationLink {
          if let bvid = item.bvid {
            VideoInfoView(video: Video.preview(id: bvid, title: item.displayName, cover: item.cover ?? "", author: item.upper?.name))
          }
        } label: {
          HStack(spacing: 12) {
            RemoteImage(url: httpsURL(item.cover ?? ""), pixels: 480)
              .frame(width: 120, height: 68)
              .clipShape(.rect(cornerRadius: 10))
            VStack(alignment: .leading, spacing: 4) {
              Text(item.displayName).font(.subheadline.weight(.medium)).lineLimit(2)
              if let upper = item.upper?.name {
                Text(upper).font(.caption).foregroundStyle(.secondary).lineLimit(1)
              }
            }
          }
        }
        .onAppear { loadMoreIfNeeded(current: item) }
      }
      if busy { ProgressView().frame(maxWidth: .infinity) }
    }
    .navigationTitle(folder.title)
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
    guard !busy, let uid = accounts.state.active else { return }
    busy = true
    defer { busy = false }
    let pageNumber = reset ? 1 : (Int(next ?? "1") ?? 1)
    do {
      let page = try await BiliAPI.shared.favoriteMedia(
        folder.id, page: pageNumber, term: "", user: uid)
      if reset { items = page.items } else { items += page.items }
      next = page.next
      error = nil
    } catch {
      self.error = error.localizedDescription
    }
  }

  private func loadMoreIfNeeded(current: FavoriteMedia) {
    guard let last = items.last, last.id == current.id, next != nil, !busy else { return }
    Task { await load(reset: false) }
  }
}

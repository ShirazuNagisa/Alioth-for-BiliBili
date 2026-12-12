import SwiftUI

/// Search over the extracted UnifiedSearch service (suggestions + paged domains).
struct SearchView: View {
  @EnvironmentObject private var accounts: AccountContext
  @State private var query = ""
  @State private var keyword = ""
  @State private var domain: SearchDomain = .mixed
  @State private var order = ""
  @State private var duration = 0
  @State private var hits: [SearchHit] = []
  @State private var next: String?
  @State private var busy = false
  @State private var error: String?
  @State private var suggestions: [String] = []
  @State private var history: [String] = []

  private var owner: String? { accounts.state.active }

  var body: some View {
    VStack(spacing: 0) {
      Picker("分区", selection: $domain) {
        ForEach(SearchDomain.tabs, id: \.self) { Text($0.rawValue).tag($0) }
      }
      .pickerStyle(.segmented)
      .padding(.horizontal)
      .onChange(of: domain) { _, _ in
        if !keyword.isEmpty { Task { await run(reset: true) } }
      }
      HStack(spacing: 10) {
        Menu {
          Button("综合排序") { order = ""; rerun() }
          Button("最多播放") { order = "click"; rerun() }
          Button("最新发布") { order = "pubdate"; rerun() }
          Button("最多弹幕") { order = "dm"; rerun() }
        } label: {
          Label(orderLabel, systemImage: "arrow.up.arrow.down")
        }
        .buttonStyle(.glass)
        Menu {
          Button("全部时长") { duration = 0; rerun() }
          Button("10 分钟内") { duration = 1; rerun() }
          Button("10–30 分钟") { duration = 2; rerun() }
          Button("30–60 分钟") { duration = 3; rerun() }
          Button("60 分钟以上") { duration = 4; rerun() }
        } label: {
          Label(durationLabel, systemImage: "clock")
        }
        .buttonStyle(.glass)
        Spacer()
      }
      .padding(.horizontal)
      .padding(.top, 8)

      Group {
        if keyword.isEmpty {
          idleList
        } else {
          resultsList
        }
      }
    }
    .navigationTitle("搜索")
    .searchable(text: $query, prompt: "搜索视频、UP 主、番剧…")
    .onSubmit(of: .search) { submit() }
    .task(id: query) {
      guard !query.isEmpty, query != keyword else { suggestions = []; return }
      try? await Task.sleep(for: .milliseconds(300))
      guard !Task.isCancelled else { return }
      suggestions = (try? await BiliAPI.shared.searchSuggestions(query, owner: owner)) ?? []
    }
    .task { await loadHistory() }
  }

  private var idleList: some View {
    List {
      if !suggestions.isEmpty {
        Section("建议") {
          ForEach(suggestions, id: \.self) { word in
            Button(word) { query = word; submit() }
          }
        }
      }
      if !history.isEmpty {
        Section {
          ForEach(history, id: \.self) { word in
            Button(word) { query = word; submit() }
          }
          .onDelete { offsets in
            for index in offsets { removeHistory(history[index]) }
          }
        } header: {
          HStack {
            Text("历史记录")
            Spacer()
            Button("清除", role: .destructive) { clearHistory() }
          }
        }
      }
    }
  }

  private var resultsList: some View {
    List {
      ForEach(hits) { hit in
        switch hit.content {
        case .video(let video):
          NavigationLink { VideoInfoView(video: video) } label: {
            SearchVideoRow(video: video)
          }
        case .person(let person):
          SearchPersonRow(person: person)
        case .link(_, let card), .external(_, let card):
          VStack(alignment: .leading, spacing: 4) {
            Text(card.title).font(.subheadline.weight(.medium))
            Text(card.description).font(.caption).foregroundStyle(.secondary).lineLimit(2)
          }
        }
      }
      if busy { ProgressView().frame(maxWidth: .infinity) }
      if next != nil && !busy {
        Button("加载更多", systemImage: "arrow.down.circle") { Task { await run(reset: false) } }
          .frame(maxWidth: .infinity)
      }
    }
    .overlay {
      if hits.isEmpty && !busy {
        ContentUnavailableView.search(text: keyword)
      }
    }
    .alert("搜索失败", isPresented: Binding(get: { error != nil }, set: { if !$0 { error = nil } })) {
      Button("好") {}
    } message: {
      Text(error ?? "")
    }
  }

  private var orderLabel: String {
    switch order {
    case "click": "最多播放"
    case "pubdate": "最新发布"
    case "dm": "最多弹幕"
    default: "综合排序"
    }
  }

  private var durationLabel: String {
    switch duration {
    case 1: "10 分钟内"
    case 2: "10–30 分钟"
    case 3: "30–60 分钟"
    case 4: "60 分钟以上"
    default: "全部时长"
    }
  }

  private func rerun() {
    if !keyword.isEmpty { Task { await run(reset: true) } }
  }

  private func submit() {
    let term = query.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !term.isEmpty else { return }
    keyword = term
    SearchHistoryStore.enqueue(.record(term)) { _ in }
    Task { await run(reset: true) }
  }

  private func run(reset: Bool) async {
    guard !busy else { return }
    busy = true
    defer { busy = false }
    let pageNumber = reset ? 1 : (Int(next ?? "1") ?? 1)
    do {
      var fields: [String: String] = [:]
      if !order.isEmpty { fields["order"] = order }
      if duration > 0 { fields["duration"] = String(duration) }
      let page = try await BiliAPI.shared.searchPage(
        keyword, domain: domain, page: pageNumber, fields: fields, owner: owner)
      if reset { hits = page.items } else { hits += page.items }
      next = page.next
      error = nil
    } catch {
      self.error = error.localizedDescription
    }
  }

  private func loadHistory() async {
    history = SearchHistoryStore.preview(await SearchHistoryStore.snapshot())
  }

  private func removeHistory(_ word: String) {
    history.removeAll { $0 == word }
    SearchHistoryStore.enqueue(.remove(word)) { _ in }
  }

  private func clearHistory() {
    history = []
    SearchHistoryStore.enqueue(.clear) { _ in }
  }
}

private struct SearchVideoRow: View {
  let video: Video

  var body: some View {
    HStack(alignment: .top, spacing: 12) {
      RemoteImage(url: httpsURL(video.pic), pixels: 480)
        .frame(width: 120, height: 68)
        .clipShape(.rect(cornerRadius: 10))
      VStack(alignment: .leading, spacing: 4) {
        Text(video.title).font(.subheadline.weight(.medium)).lineLimit(2)
        Text(MediaStats.line(views: video.stat?.view, danmaku: video.stat?.danmaku))
          .font(.caption).foregroundStyle(.secondary)
        if let owner = video.owner?.name {
          Text(owner).font(.caption).foregroundStyle(.secondary).lineLimit(1)
        }
      }
    }
    .padding(.vertical, 4)
  }
}

private struct SearchPersonRow: View {
  let person: SearchHit.Person

  var body: some View {
    HStack(spacing: 12) {
      RemoteImage(url: person.creator.face.flatMap(httpsURL), pixels: 160)
        .frame(width: 48, height: 48)
        .clipShape(.circle)
      VStack(alignment: .leading, spacing: 2) {
        Text(person.creator.uname ?? "UP 主").font(.subheadline.weight(.medium))
        Text(person.meta).font(.caption).foregroundStyle(.secondary).lineLimit(1)
      }
    }
    .padding(.vertical, 4)
  }
}

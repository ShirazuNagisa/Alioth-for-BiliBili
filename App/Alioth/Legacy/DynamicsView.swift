import SwiftUI

/// Dynamics feed over the extracted DynamicAPI (guest-capable).
struct DynamicsView: View {
  @EnvironmentObject private var accounts: AccountContext
  @State private var entries: [DynamicEntry] = []
  @State private var next: String?
  @State private var busy = false
  @State private var error: String?
  @State private var started = false

  var body: some View {
    List {
      ForEach(entries) { entry in
        NavigationLink { DynamicDetailView(id: entry.id) } label: {
          DynamicCard(entry: entry)
        }
        .buttonStyle(.plain)
        .onAppear { loadMoreIfNeeded(current: entry) }
      }
      if busy {
        ProgressView().frame(maxWidth: .infinity)
      } else if entries.isEmpty && error == nil {
        ContentUnavailableView("暂无动态", systemImage: "bolt.heart")
      }
    }
    .navigationTitle("动态")
    .refreshable { await load(reset: true) }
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
      let page = try await BiliAPI.shared.dynamics(offset: reset ? nil : next, user: accounts.state.active)
      if reset { entries = page.items } else { entries += page.items }
      next = page.next
      error = nil
    } catch {
      self.error = error.localizedDescription
    }
  }

  private func loadMoreIfNeeded(current: DynamicEntry) {
    guard let last = entries.last, last.id == current.id, next != nil, !busy else { return }
    Task { await load(reset: false) }
  }
}

private struct DynamicCard: View {
  let entry: DynamicEntry

  var body: some View {
    VStack(alignment: .leading, spacing: 10) {
      HStack(spacing: 10) {
        RemoteImage(url: entry.authorFace, pixels: 128)
          .frame(width: 40, height: 40)
          .clipShape(.circle)
        VStack(alignment: .leading, spacing: 2) {
          Text(entry.author).font(.subheadline.weight(.semibold))
          Text(entry.date).font(.caption).foregroundStyle(.secondary)
        }
      }

      if let title = entry.opusTitle, !title.isEmpty {
        Text(title).font(.headline)
      }
      if !entry.body.isEmpty {
        Text(entry.body).font(.body)
      }

      if let card = entry.card {
        cardView(card)
      }

      HStack(spacing: 20) {
        if let count = entry.forwardCount { stat("arrow.turn.up.right", count) }
        if let count = entry.commentCount { stat("bubble.left", count) }
        if let count = entry.likeCount { stat("hand.thumbsup", count) }
      }
      .font(.caption)
      .foregroundStyle(.secondary)
    }
    .padding(.vertical, 6)
  }

  @ViewBuilder
  private func cardView(_ card: MomentVideo) -> some View {
    if let preview = card.preview {
      NavigationLink { PlayerView(video: preview) } label: {
        HStack(spacing: 12) {
          RemoteImage(url: card.cover, pixels: 480)
            .frame(width: 120, height: 68)
            .clipShape(.rect(cornerRadius: 10))
          VStack(alignment: .leading, spacing: 4) {
            Text(card.title).font(.subheadline.weight(.medium)).lineLimit(2)
            if let duration = card.duration {
              Text(duration).font(.caption).foregroundStyle(.secondary)
            }
          }
          Spacer()
        }
        .padding(10)
        .glassEffect(.regular, in: .rect(cornerRadius: 14))
      }
      .buttonStyle(.plain)
    }
  }

  private func stat(_ symbol: String, _ count: Int64) -> some View {
    Label(MediaStats.line(views: Int(count)).isEmpty ? "\(count)" : "\(count)", systemImage: symbol)
  }
}

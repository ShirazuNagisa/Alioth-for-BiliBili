import SwiftUI

/// Dynamic detail: full entry + its comment thread (.linkedDiscussion equivalent).
struct DynamicDetailView: View {
  let id: String
  @EnvironmentObject private var accounts: AccountContext
  @State private var entry: DynamicEntry?
  @State private var comments: [Reply] = []
  @State private var next: String?
  @State private var busy = false
  @State private var error: String?

  var body: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: 16) {
        if let entry {
          header(entry)
          if !entry.body.isEmpty {
            Text(entry.body).font(.body)
          }
          if let card = entry.card {
            DynamicVideoCard(card: card)
          }
        } else if busy {
          ProgressView().frame(maxWidth: .infinity).padding(.top, 60)
        }

        Text("评论").font(.headline)
        if comments.isEmpty && !busy {
          Text("暂无评论").font(.footnote).foregroundStyle(.secondary)
        }
        ForEach(comments) { reply in
          HStack(alignment: .top, spacing: 10) {
            RemoteImage(url: reply.member?.avatar.flatMap(httpsURL), pixels: 128)
              .frame(width: 36, height: 36)
              .clipShape(.circle)
            VStack(alignment: .leading, spacing: 4) {
              Text(reply.member?.uname ?? "用户")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
              Text(reply.content.message).font(.subheadline)
              Text("\(reply.like ?? 0)赞").font(.caption2).foregroundStyle(.tertiary)
            }
          }
          .padding(.vertical, 4)
          .overlay(alignment: .bottom) { Divider() }
        }
        if next != nil {
          Button("加载更多评论") { Task { await loadComments(reset: false) } }
            .frame(maxWidth: .infinity)
        }
        if busy { ProgressView().frame(maxWidth: .infinity) }
      }
      .padding(20)
    }
    .navigationTitle("动态详情")
    .navigationBarTitleDisplayMode(.inline)
    .task { await loadAll() }
    .alert("加载失败", isPresented: Binding(get: { error != nil }, set: { if !$0 { error = nil } })) {
      Button("好") {}
    } message: {
      Text(error ?? "")
    }
  }

  @ViewBuilder
  private func header(_ entry: DynamicEntry) -> some View {
    HStack(spacing: 10) {
      RemoteImage(url: entry.authorFace, pixels: 128)
        .frame(width: 44, height: 44)
        .clipShape(.circle)
      VStack(alignment: .leading, spacing: 2) {
        Text(entry.author).font(.subheadline.weight(.semibold))
        Text(entry.date).font(.caption).foregroundStyle(.secondary)
      }
      Spacer()
      HStack(spacing: 16) {
        if let count = entry.likeCount { Label("\(count)", systemImage: "hand.thumbsup") }
        if let count = entry.commentCount { Label("\(count)", systemImage: "bubble.left") }
        if let count = entry.forwardCount { Label("\(count)", systemImage: "arrow.turn.up.right") }
      }
      .font(.caption)
      .foregroundStyle(.secondary)
    }
  }

  private func loadAll() async {
    busy = true
    defer { busy = false }
    do {
      entry = try await BiliAPI.shared.dynamic(id, expectedAccount: accounts.state.active ?? "")
      await loadComments(reset: true)
    } catch {
      self.error = error.localizedDescription
    }
  }

  private func loadComments(reset: Bool) async {
    guard let entry, let oid = entry.replyOID else { return }
    do {
      let page = try await BiliAPI.shared.replies(
        oid: oid, type: entry.replyType ?? 17, root: nil, sort: 2, cursor: reset ? nil : next)
      if reset { comments = page.items } else { comments += page.items }
      next = page.next
    } catch {
      self.error = error.localizedDescription
    }
  }
}

struct DynamicVideoCard: View {
  let card: MomentVideo

  var body: some View {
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
}

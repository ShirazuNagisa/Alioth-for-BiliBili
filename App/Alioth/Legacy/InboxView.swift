import SwiftUI

/// Private messages: conversation list + history over the extracted IM services.
struct InboxView: View {
  @EnvironmentObject private var accounts: AccountContext
  @State private var conversations: [Conversation] = []
  @State private var next: String?
  @State private var busy = false
  @State private var error: String?
  @State private var started = false

  var body: some View {
    Group {
      if accounts.state.active == nil {
        ContentUnavailableView("需要登录", systemImage: "message", description: Text("登录后查看私信。"))
      } else {
        List {
          ForEach(conversations) { conversation in
            NavigationLink {
              ChatView(conversation: conversation)
            } label: {
              HStack(spacing: 12) {
                RemoteImage(url: conversation.account_info?.pic_url.flatMap(httpsURL), pixels: 160)
                  .frame(width: 48, height: 48)
                  .clipShape(.circle)
                VStack(alignment: .leading, spacing: 4) {
                  HStack {
                    Text(conversation.account_info?.name ?? conversation.group_name ?? "用户")
                      .font(.subheadline.weight(.semibold))
                    Spacer()
                    if let ts = conversation.top_ts, ts > 0 {
                      Text(MediaStats.published(ts) ?? "")
                        .font(.caption2).foregroundStyle(.tertiary)
                    }
                  }
                  Text(conversation.last_msg?.content ?? "")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                }
                if let unread = conversation.unread_count, unread > 0 {
                  Text("\(unread)")
                    .font(.caption2.weight(.bold))
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(.red, in: .capsule)
                    .foregroundStyle(.white)
                }
              }
              .padding(.vertical, 4)
            }
          }
          if busy { ProgressView().frame(maxWidth: .infinity) }
        }
        .refreshable { await load(reset: true) }
      }
    }
    .navigationTitle("私信")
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
    guard let uid = accounts.state.active, !busy else { return }
    busy = true
    defer { busy = false }
    do {
      let page = try await BiliAPI.shared.conversations(cursor: reset ? nil : next, owner: uid)
      if reset { conversations = page.items } else { conversations += page.items }
      next = page.next
      error = nil
    } catch {
      self.error = error.localizedDescription
    }
  }
}

private struct ChatView: View {
  let conversation: Conversation
  @EnvironmentObject private var accounts: AccountContext
  @State private var messages: [DirectMessage] = []
  @State private var busy = false
  @State private var started = false

  private var uid: Int64 { Int64(accounts.state.active ?? "") ?? 0 }

  var body: some View {
    ScrollViewReader { proxy in
      List {
        ForEach(messages) { message in
          HStack {
            if message.sender_uid == uid { Spacer(minLength: 60) }
            Text(message.content ?? "")
              .padding(10)
              .background(message.sender_uid == uid ? Color.accentColor.opacity(0.85) : Color.secondary.opacity(0.15), in: .rect(cornerRadius: 14))
              .foregroundStyle(message.sender_uid == uid ? .white : .primary)
            if message.sender_uid != uid { Spacer(minLength: 60) }
          }
          .listRowSeparator(.hidden)
          .id(message.id)
        }
        if busy { ProgressView().frame(maxWidth: .infinity) }
      }
      .listStyle(.plain)
      .onChange(of: messages.count) { _, _ in
        if let last = messages.last {
          withAnimation { proxy.scrollTo(last.id, anchor: .bottom) }
        }
      }
    }
    .navigationTitle(conversation.account_info?.name ?? conversation.group_name ?? "对话")
    .navigationBarTitleDisplayMode(.inline)
    .task {
      guard !started else { return }
      started = true
      await loadHistory()
    }
  }

  private func loadHistory() async {
    guard !busy, let owner = accounts.state.active else { return }
    busy = true
    defer { busy = false }
    do {
      let page = try await BiliAPI.shared.messages(conversation, cursor: nil, uid: owner)
      messages = Array(page.items.reversed())
    } catch {
      messages = []
    }
  }
}

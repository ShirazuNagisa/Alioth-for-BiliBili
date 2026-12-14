import AliothDesignSystem
import SwiftUI

/// 媒体库列表页的公共骨架：登录门禁、加载/错误/空态、分页与下拉刷新。
///
/// 五个入口和收藏夹内页只换数据源与文案，列表行为在这里统一。
struct LibraryListPage: View {
  let title: String
  let emptyTitle: String
  let emptyDescription: String
  let emptySystemImage: String
  let model: LibraryViewModel

  @Environment(\.accountModel) private var account
  @State private var showsLogin = false

  var body: some View {
    content
      .navigationTitle(title)
      .sheet(isPresented: $showsLogin) {
        NavigationStack { LoginView() }
      }
      // 账号切换（登录 / 换号）时重新开始，不把上一个账号的数据留在列表里。
      .task(id: account?.status.profile?.uid) {
        guard account?.status.isSignedIn == true else { return }
        await model.reloadForAccount()
      }
  }

  // MARK: - 内容

  @ViewBuilder private var content: some View {
    if account?.status.isSignedIn != true {
      guestState
    } else if model.items.isEmpty && (model.isLoading || !model.hasLoaded) {
      ProgressView("正在加载…")
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    } else if model.items.isEmpty, let message = model.errorMessage {
      failureState(message)
    } else if model.items.isEmpty {
      emptyState
    } else {
      list
    }
  }

  private var list: some View {
    List {
      ForEach(model.items) { item in
        LibraryRowLink(item: item)
          .onAppear {
            guard item.id == model.items.last?.id else { return }
            Task { await model.loadMore() }
          }
      }
      footer
    }
    .listStyle(.plain)
    .refreshable { await model.refresh() }
  }

  @ViewBuilder private var footer: some View {
    if model.isLoadingMore {
      ProgressView()
        .frame(maxWidth: .infinity)
        .padding(.vertical, Spacing.l)
        .listRowSeparator(.hidden)
    } else if let message = model.errorMessage {
      VStack(spacing: Spacing.s) {
        Text(message)
          .font(.footnote)
          .foregroundStyle(Color.secondary)
          .multilineTextAlignment(.center)
        Button("重试") { Task { await model.refresh() } }
      }
      .padding(.vertical, Spacing.l)
      .frame(maxWidth: .infinity)
      .listRowSeparator(.hidden)
    } else if model.isFinished {
      Text("没有更多了")
        .font(.footnote)
        .foregroundStyle(Color.secondary)
        .padding(.vertical, Spacing.l)
        .frame(maxWidth: .infinity)
        .listRowSeparator(.hidden)
    }
  }

  // MARK: - 状态

  private var emptyState: some View {
    ContentUnavailableView {
      Label(emptyTitle, systemImage: emptySystemImage)
    } description: {
      Text(emptyDescription)
    }
  }

  private func failureState(_ message: String) -> some View {
    ContentUnavailableView {
      Label("无法加载内容", systemImage: "wifi.exclamationmark")
    } description: {
      Text(message)
    } actions: {
      Button("重试") { Task { await model.refresh() } }
    }
  }

  private var guestState: some View {
    ContentUnavailableView {
      Label("登录后查看媒体库", systemImage: "rectangle.stack")
    } description: {
      Text("登录账号后可以查看媒体库。")
    } actions: {
      Button("登录") { showsLogin = true }
        .buttonStyle(.borderedProminent)
    }
  }
}

/// 把展示目标转成类型化路由；没有目的地的条目保持普通行（灰态、无箭头）。
private struct LibraryRowLink: View {
  let item: LibraryRowModel

  var body: some View {
    if let route {
      NavigationLink(value: route) {
        LibraryRow(item: item)
      }
    } else {
      LibraryRow(item: item)
    }
  }

  private var route: Route? {
    switch item.target {
    case .video(let bvid, let cid):
      return .video(bvid: bvid, cid: cid)
    case .season(let id):
      return id > 0 ? .season(id: id) : nil
    case .folder(let id):
      return id > 0 ? .folder(id: id) : nil
    case .creator(let mid):
      return mid > 0 ? .creator(mid: mid) : nil
    case .live(let roomID):
      return roomID > 0 ? .live(roomID: roomID) : nil
    case .unavailable:
      return nil
    }
  }
}

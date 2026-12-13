import SwiftUI

/// Video page: detail, engagement actions, parts and top comments.
struct VideoInfoView: View {
  let video: Video
  @EnvironmentObject private var accounts: AccountContext
  @State private var full: Video?
  @State private var engagement = VideoEngagement()
  @State private var comments: [Reply] = []
  @State private var commentsNext: String?
  @State private var busy = false
  @State private var message: String?
  @State private var downloadMessage: String?

  private var shown: Video { full ?? video }
  private var item: EngagementItem {
    EngagementItem(bvid: shown.bvid, aid: shown.aid, episode: nil, copyright: shown.copyright)
  }
  private var uid: String? { accounts.state.active }

  var body: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: 16) {
        NavigationLink { PlayerView(video: shown) } label: {
          ZStack {
            RemoteImage(url: httpsURL(shown.pic), pixels: 1024)
              .aspectRatio(16 / 9, contentMode: .fit)
            Image(systemName: "play.circle.fill")
              .font(.system(size: 56))
              .foregroundStyle(.white)
              .shadow(radius: 8)
          }
          .clipShape(.rect(cornerRadius: 16))
        }
        .buttonStyle(.plain)

        Text(shown.title)
          .font(.title3.weight(.semibold))

        HStack(spacing: 12) {
          if let owner = shown.owner?.name {
            if let mid = shown.owner?.mid {
              NavigationLink { CreatorSpaceView(mid: mid, name: owner, face: shown.owner?.face) } label: {
                Label(owner, systemImage: "person.crop.circle")
              }
            } else {
              Label(owner, systemImage: "person.crop.circle")
            }
          }
          if let published = MediaStats.published(shown.pubdate) {
            Label(published, systemImage: "calendar")
          }
        }
        .font(.subheadline)
        .foregroundStyle(.secondary)

        Text(MediaStats.line(views: shown.stat?.view, danmaku: shown.stat?.danmaku))
          .font(.footnote)
          .foregroundStyle(.secondary)

        actions

        if let desc = shown.desc, !desc.isEmpty {
          Text(desc)
            .font(.body)
            .textSelection(.enabled)
        }

        if let parts = shown.pages, parts.count > 1 {
          Text("分 P（\(parts.count)）")
            .font(.headline)
            .padding(.top, 8)
          ForEach(Array(parts.enumerated()), id: \.offset) { index, part in
            NavigationLink { PlayerView(video: shown, cid: part.cid) } label: {
              HStack {
                Text(part.part)
                  .font(.subheadline)
                  .lineLimit(1)
                Spacer()
                if let duration = part.duration {
                  Text(clockText(Double(duration)))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                }
                Image(systemName: "chevron.right")
                  .font(.caption)
                  .foregroundStyle(.tertiary)
              }
              .padding(.vertical, 6)
            }
            .buttonStyle(.plain)
            .overlay(alignment: .bottom) {
              if index < parts.count - 1 { Divider() }
            }
          }
        }

        Text("评论")
          .font(.headline)
          .padding(.top, 8)
        commentList

        NavigationLink { PlayerView(video: shown) } label: {
          Label("播放视频", systemImage: "play.rectangle.fill")
            .font(.headline)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 4)
        }
        .buttonStyle(.glassProminent)

        Button {
          listenNow()
        } label: {
          Label("听视频", systemImage: "headphones")
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(.glass)

        Button {
          Task { await cacheCurrent() }
        } label: {
          Label("缓存到离线", systemImage: "arrow.down.circle")
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(.glass)
      }
      .padding(20)
    }
    .navigationBarTitleDisplayMode(.inline)
    .task { await loadAll() }
    .alert("提示", isPresented: Binding(get: { message != nil }, set: { if !$0 { message = nil } })) {
      Button("好") {}
    } message: {
      Text(message ?? "")
    }
    .alert("离线缓存", isPresented: Binding(get: { downloadMessage != nil }, set: { if !$0 { downloadMessage = nil } })) {
      Button("好") {}
    } message: {
      Text(downloadMessage ?? "")
    }
  }

  private var actions: some View {
    HStack(spacing: 10) {
      actionButton("hand.thumbsup", engagement.liked ? "已赞" : "点赞", engaged: engagement.liked) { Task { await like() } }
      actionButton("hand.thumbsdown", "不喜欢", engaged: engagement.disliked) { Task { await dislike() } }
      actionButton("yensign.circle", engagement.coins > 0 ? "已投币 \(engagement.coins)" : "投币", engaged: engagement.contributed) { Task { await coin() } }
      actionButton("star", engagement.starred ? "已收藏" : "收藏", engaged: engagement.starred) { Task { await favorite() } }
      actionButton("bolt", "三连", engaged: engagement.complete) { Task { await triple() } }
    }
  }

  private func actionButton(_ symbol: String, _ title: String, engaged: Bool, action: @escaping () -> Void) -> some View {
    Button(action: action) {
      VStack(spacing: 4) {
        Image(systemName: symbol)
        Text(title).font(.caption2)
      }
      .frame(maxWidth: .infinity)
    }
    .buttonStyle(.glass)
    .tint(engaged ? .orange : nil)
    .disabled(busy)
  }

  @ViewBuilder
  private var commentList: some View {
    if comments.isEmpty {
      Text("暂无评论").font(.footnote).foregroundStyle(.secondary)
    } else {
      ForEach(comments) { reply in
        HStack(alignment: .top, spacing: 10) {
          RemoteImage(url: reply.member?.avatar.flatMap(httpsURL), pixels: 128)
            .frame(width: 36, height: 36)
            .clipShape(.circle)
          VStack(alignment: .leading, spacing: 4) {
            Text(reply.member?.uname ?? "用户")
              .font(.caption.weight(.semibold))
              .foregroundStyle(.secondary)
            Text(reply.content.message)
              .font(.subheadline)
              .textSelection(.enabled)
            Text("\(reply.like ?? 0)赞")
              .font(.caption2)
              .foregroundStyle(.tertiary)
          }
        }
        .padding(.vertical, 6)
        .overlay(alignment: .bottom) { Divider() }
      }
      if commentsNext != nil {
        Button("加载更多评论") { Task { await loadComments(reset: false) } }
          .frame(maxWidth: .infinity)
          .padding(.top, 8)
      }
    }
  }

  private func loadAll() async {
    if let detail = try? await BiliAPI.shared.detail(shown.bvid) {
      full = detail
    }
    await loadEngagement()
    await loadComments(reset: true)
  }

  private func loadEngagement() async {
    guard let uid else { return }
    engagement = (try? await BiliAPI.shared.read(
      "/x/web-interface/archive/relation", ["bvid": shown.bvid],
      expectedAccount: uid, as: VideoEngagement.self)) ?? VideoEngagement()
  }

  private func loadComments(reset: Bool) async {
    guard let aid = shown.aid ?? ArchiveNumber.av(shown.bvid) else { return }
    do {
      let page = try await BiliAPI.shared.replies(
        oid: aid, type: 1, root: nil, sort: 0, cursor: reset ? nil : commentsNext)
      if reset { comments = page.items } else { comments += page.items }
      commentsNext = page.next
    } catch {
      message = error.localizedDescription
    }
  }

  private func perform(_ body: (String) async throws -> Void) async {
    guard let uid else { message = "请先登录"; return }
    guard !busy else { return }
    busy = true
    defer { busy = false }
    do { try await body(uid) } catch { message = error.localizedDescription }
  }

  private func like() async {
    let next = !engagement.liked
    await perform { owner in
      let request = try PlaybackSocialRequest.like(item, on: next)
      try await BiliAPI.shared.submit(request.path, request.fields, expectedAccount: owner)
      engagement.liked = next
      if next { engagement.disliked = false }
    }
  }

  private func dislike() async {
    guard let aid = item.aid ?? ArchiveNumber.av(item.bvid) else { return }
    let next = !engagement.disliked
    await perform { owner in
      try await BiliAPI.shared.archiveDislike(aid, undo: !next, owner: owner)
      engagement.disliked = next
      if next { engagement.liked = false }
    }
  }

  private func coin() async {
    await perform { owner in
      let request = try PlaybackSocialRequest.coin(item, amount: 1, already: engagement.coins, withLike: false)
      try await BiliAPI.shared.submit(request.path, request.fields, expectedAccount: owner)
      engagement.coins += 1
      message = "已投币"
    }
  }

  private func triple() async {
    await perform { owner in
      let request = try PlaybackSocialRequest.triple(item)
      let raw = try await BiliAPI.shared.submitResponse(request.path, request.fields, expectedAccount: owner)
      struct Response: Decodable { let data: VideoEngagement }
      let result = try JSONDecoder().decode(Response.self, from: raw).data
      engagement.addTriple(result)
      message = engagement.complete ? "三连成功" : "已提交三连"
    }
  }

  private func favorite() async {
    guard let rid = item.rid else { message = "没有可收藏的稿件"; return }
    await perform { owner in
      let rows = try await BiliAPI.shared.folders(
        uid: owner, videoID: rid, resourceType: item.type, expectedAccount: owner)
      if rows.contains(where: { $0.fav_state == 1 }) {
        engagement.starred = true
        message = "已经收藏过了"
        return
      }
      guard let folder = rows.first else { throw ServiceError("没有可用的收藏夹") }
      try await BiliAPI.shared.submit(
        "/x/v3/fav/resource/batch-deal",
        ["resources": "\(rid):\(item.type)", "add_media_ids": String(folder.id)],
        expectedAccount: owner)
      engagement.starred = true
      message = "已收藏到「\(folder.title)」"
    }
  }

  private func listenNow() {
    let cid = shown.cid ?? shown.pages?.first?.cid ?? 0
    guard cid > 0 else { downloadMessage = "缺少分集信息"; return }
    let track = ListenTrack(shown, cid: cid)
    ListenQueue.shared.activate(account: accounts.state.active)
    ListenQueue.shared.playRow(track, local: true)
    downloadMessage = "正在后台播放（听视频）"
  }

  private func cacheCurrent() async {
    let cid = shown.cid ?? shown.pages?.first?.cid ?? 0
    guard cid > 0 else { downloadMessage = "缺少分集信息"; return }
    let owner = accounts.state.owner(.role(.video)) ?? ""
    if let problem = await Downloads.shared.add(shown, cid: cid, owner: owner) {
      downloadMessage = problem
    } else {
      downloadMessage = "已加入离线缓存"
    }
  }
}

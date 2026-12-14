import AliothDesignSystem
import Foundation
import Observation
import SwiftUI

/// 番剧 / 影视详情：封面、评分、简介与选集。
///
/// 详情走 `/pgc/view/web/season`（游客可用），选集条目直接来自内核
/// `SeasonInfo.groups`；点击可播集时用内核 `SeasonInfo.Episode` 构造
/// `PlaybackEpisode`，全屏呈现 `EpisodePlayerView`。
///
/// 不可播的集只置灰并显示内核给的 `accessReason`，**不伪造可播状态**；
/// 追番只在登录后显示，游客给一句提示。
struct SeasonDetailView: View {
  let id: Int64

  @State private var model: SeasonDetailViewModel
  @State private var playing: PlaybackEpisode?
  @State private var issue: String?

  @Environment(\.playbackSession) private var playback
  @Environment(\.accountModel) private var account
  @Environment(\.activeRootTab) private var activeTab
  @Environment(\.dynamicTypeSize) private var dynamicTypeSize

  init(id: Int64) {
    self.init(id: id, service: BrowseServiceAdapter())
  }

  init(id: Int64, service: any SeasonDetailProviding) {
    self.id = id
    _model = State(initialValue: SeasonDetailViewModel(id: id, service: service))
  }

  var body: some View {
    ScrollView {
      content
        .padding(.horizontal, Spacing.l)
        .padding(.vertical, Spacing.l)
    }
    .navigationTitle(model.detail?.title ?? "番剧")
    .navigationBarTitleDisplayMode(.inline)
    .refreshable { await model.refresh() }
    .task { await model.load() }
    .fullScreenCover(item: $playing) { episode in
      if let playback {
        EpisodePlayerView(episode: episode, session: playback)
          .environment(\.activeRootTab, activeTab)
      } else {
        ContentUnavailableView("无法播放", systemImage: "play.slash")
      }
    }
    .alert("无法完成操作", isPresented: issueBinding) {
      Button("好", role: .cancel) { issue = nil; model.clearActionError() }
    } message: {
      Text(verbatim: alertMessage)
    }
  }

  // MARK: - 内容

  @ViewBuilder private var content: some View {
    if let detail = model.detail {
      detailContent(detail)
    } else if model.isLoading || !model.hasLoaded {
      skeleton
    } else if let message = model.errorMessage {
      failureState(message)
    } else {
      ContentUnavailableView("作品暂不可用", systemImage: "tv")
    }
  }

  private func detailContent(_ detail: SeasonDetailModel) -> some View {
    VStack(alignment: .leading, spacing: Spacing.xl) {
      if let message = model.errorMessage {
        inlineFailure(message)
      }
      header(detail)
      if let summary = detail.summary, !summary.isEmpty {
        summarySection(summary)
      }
      if !detail.groups.isEmpty {
        episodesSection(detail)
      }
    }
  }

  // MARK: - 头部

  private func header(_ detail: SeasonDetailModel) -> some View {
    Group {
      if dynamicTypeSize.isAccessibilitySize {
        VStack(alignment: .leading, spacing: Spacing.l) {
          cover(detail)
          headerInfo(detail)
        }
      } else {
        HStack(alignment: .top, spacing: Spacing.l) {
          cover(detail)
          headerInfo(detail)
        }
      }
    }
  }

  private func cover(_ detail: SeasonDetailModel) -> some View {
    ArtworkImage(url: detail.coverURL)
      .frame(width: 112, height: 149)
      .clipShape(.rect(cornerRadius: CornerRadius.card, style: .continuous))
      .accessibilityHidden(true)
  }

  private func headerInfo(_ detail: SeasonDetailModel) -> some View {
    VStack(alignment: .leading, spacing: Spacing.s) {
      Text(verbatim: detail.title)
        .font(.title3.weight(.semibold))
        .lineLimit(dynamicTypeSize.isAccessibilitySize ? 5 : 3)

      if let subtitle = detail.subtitle, !subtitle.isEmpty {
        Text(verbatim: subtitle)
          .font(.subheadline)
          .foregroundStyle(Color.secondary)
          .lineLimit(3)
      }

      if let rating = detail.rating {
        ratingRow(rating)
      }

      if let meta = metaLine(detail) {
        Text(verbatim: meta)
          .font(.caption)
          .foregroundStyle(Color.secondary)
          .lineLimit(3)
      }

      if let restriction = detail.restriction, !restriction.isEmpty {
        Label(restriction, systemImage: "exclamationmark.triangle")
          .font(.caption)
          .foregroundStyle(Color.orange)
      }

      followControl(detail)
    }
    .frame(maxWidth: .infinity, alignment: .leading)
  }

  private func ratingRow(_ rating: SeasonRatingModel) -> some View {
    HStack(spacing: Spacing.xs) {
      Image(systemName: "star.fill")
        .font(.caption)
        .foregroundStyle(Color.yellow)
      Text(verbatim: String(format: "%.1f", rating.score))
        .font(.subheadline.weight(.semibold))
        .monospacedDigit()
      if let count = rating.count {
        Text(verbatim: "\(count.formatted()) 人评分")
          .font(.caption)
          .foregroundStyle(Color.secondary)
      }
    }
    .accessibilityElement(children: .combine)
  }

  private func metaLine(_ detail: SeasonDetailModel) -> String? {
    var parts = detail.styles + detail.areas
    if let views = detail.views {
      parts.append("\(CountFormatter.string(from: Int(clamping: views))) 播放")
    }
    if parts.isEmpty { return nil }
    return parts.joined(separator: " · ")
  }

  @ViewBuilder private func followControl(_ detail: SeasonDetailModel) -> some View {
    if account?.status.isSignedIn == true {
      let following = detail.isFollowed == true
      Button {
        Task { await model.toggleFollow() }
      } label: {
        HStack(spacing: Spacing.xs) {
          Image(systemName: following ? "checkmark" : "plus")
          Text(following ? "已追番" : "追番")
        }
        .font(.subheadline)
        .padding(.horizontal, Spacing.m)
        .frame(minHeight: 34)
      }
      .buttonStyle(.bordered)
      .disabled(model.isUpdatingFollow)
      .accessibilityLabel(Text(following ? "取消追番" : "追番"))
    } else {
      Text("登录后可追番")
        .font(.caption)
        .foregroundStyle(Color.secondary)
    }
  }

  // MARK: - 简介

  private func summarySection(_ summary: String) -> some View {
    VStack(alignment: .leading, spacing: Spacing.s) {
      Text("简介")
        .font(.headline)
        .accessibilityAddTraits(.isHeader)
      Text(verbatim: summary)
        .font(.callout)
        .foregroundStyle(Color.secondary)
        .fixedSize(horizontal: false, vertical: true)
    }
  }

  // MARK: - 选集

  private var episodeColumns: [GridItem] {
    if dynamicTypeSize.isAccessibilitySize {
      return [GridItem(.flexible())]
    }
    return [GridItem(.adaptive(minimum: 96), spacing: Spacing.s)]
  }

  private func episodesSection(_ detail: SeasonDetailModel) -> some View {
    VStack(alignment: .leading, spacing: Spacing.m) {
      HStack(alignment: .firstTextBaseline) {
        Text("选集")
          .font(.headline)
          .accessibilityAddTraits(.isHeader)
        Spacer(minLength: Spacing.s)
        Text(verbatim: "\(detail.playableEpisodeCount) 集可播放")
          .font(.caption)
          .foregroundStyle(Color.secondary)
      }

      ForEach(detail.groups) { group in
        VStack(alignment: .leading, spacing: Spacing.s) {
          Text(verbatim: group.title)
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(Color.secondary)
          LazyVGrid(columns: episodeColumns, spacing: Spacing.s) {
            ForEach(group.episodes) { episode in
              episodeButton(episode)
            }
          }
        }
      }
    }
  }

  private func episodeButton(_ episode: SeasonEpisodeModel) -> some View {
    Button {
      Task { await play(episode) }
    } label: {
      VStack(alignment: .leading, spacing: Spacing.xxs) {
        Text(verbatim: episode.title)
          .font(.footnote)
          .lineLimit(1)
          .foregroundStyle(episode.isPlayable ? Color.primary : Color.secondary)
        if !episode.isPlayable {
          Text(verbatim: episode.accessReason ?? "不可播放")
            .font(.caption2)
            .foregroundStyle(Color.secondary)
            .lineLimit(1)
        } else if let duration = DurationFormatter.string(from: episode.duration) {
          Text(verbatim: duration)
            .font(.caption2)
            .monospacedDigit()
            .foregroundStyle(Color.secondary)
        }
      }
      .frame(maxWidth: .infinity, minHeight: Sizing.minTapTarget, alignment: .leading)
      .padding(Spacing.s)
      .background(
        Color.secondary.opacity(episode.isPlayable ? 0.10 : 0.05),
        in: .rect(cornerRadius: CornerRadius.badge, style: .continuous)
      )
      .contentShape(Rectangle())
    }
    .buttonStyle(.plain)
    .disabled(!episode.isPlayable)
    .accessibilityLabel(Text(accessibilityText(episode)))
  }

  private func accessibilityText(_ episode: SeasonEpisodeModel) -> String {
    var parts = [episode.title]
    if let reason = episode.accessReason, !episode.isPlayable {
      parts.append(reason)
    }
    return parts.joined(separator: "，")
  }

  private func play(_ episode: SeasonEpisodeModel) async {
    guard episode.isPlayable else { return }
    guard let playbackEpisode = await model.playbackEpisode(for: episode) else {
      if model.actionError == nil { issue = "本集暂不可播放" }
      return
    }
    playing = playbackEpisode
  }

  // MARK: - 状态

  private var skeleton: some View {
    VStack(alignment: .leading, spacing: Spacing.l) {
      HStack(alignment: .top, spacing: Spacing.l) {
        Color.secondary.opacity(0.12)
          .frame(width: 112, height: 149)
          .clipShape(.rect(cornerRadius: CornerRadius.card, style: .continuous))
        VStack(alignment: .leading, spacing: Spacing.s) {
          Text(verbatim: "Placeholder title placeholder")
            .font(.title3)
          Text(verbatim: "Placeholder subtitle")
            .font(.subheadline)
          Text(verbatim: "Placeholder meta placeholder")
            .font(.caption)
        }
      }
      ForEach(0..<2, id: \.self) { _ in
        Color.secondary.opacity(0.12)
          .frame(height: 88)
          .clipShape(.rect(cornerRadius: CornerRadius.control, style: .continuous))
      }
    }
    .redacted(reason: .placeholder)
    .accessibilityHidden(true)
  }

  private func inlineFailure(_ message: String) -> some View {
    HStack(spacing: Spacing.s) {
      Image(systemName: "wifi.exclamationmark")
        .foregroundStyle(Color.secondary)
      Text(message)
        .font(.footnote)
        .foregroundStyle(Color.secondary)
        .lineLimit(2)
      Spacer(minLength: Spacing.s)
      Button("重试") { Task { await model.refresh() } }
        .font(.footnote)
    }
    .padding(Spacing.m)
    .background(
      Color.secondary.opacity(0.08),
      in: .rect(cornerRadius: CornerRadius.control, style: .continuous)
    )
  }

  private func failureState(_ message: String) -> some View {
    ContentUnavailableView {
      Label("无法加载详情", systemImage: "wifi.exclamationmark")
    } description: {
      Text(message)
    } actions: {
      Button("重试") { Task { await model.refresh() } }
    }
  }

  private var issueBinding: Binding<Bool> {
    Binding(
      get: { issue != nil || model.actionError != nil },
      set: { if !$0 { issue = nil; model.clearActionError() } })
  }

  /// 追番失败等动作错误借同一个 alert 展示。
  private var alertMessage: String {
    issue ?? model.actionError ?? ""
  }
}

// MARK: - 状态

/// 详情页状态机：展示模型 + 可播放的内核选集。
@MainActor
@Observable
final class SeasonDetailViewModel {
  let id: Int64
  @ObservationIgnored private let service: any SeasonDetailProviding

  private(set) var snapshot: SeasonPlaybackSnapshot?
  private(set) var isLoading = false
  private(set) var errorMessage: String?
  private(set) var actionError: String?
  private(set) var isUpdatingFollow = false
  private(set) var hasLoaded = false

  var detail: SeasonDetailModel? { snapshot?.detail }

  init(id: Int64, service: any SeasonDetailProviding) {
    self.id = id
    self.service = service
  }

  /// 首次加载。
  func load() async {
    guard !hasLoaded, !isLoading else { return }
    await fetch()
  }

  /// 下拉刷新 / 错误重试。
  func refresh() async {
    guard !isLoading else { return }
    await fetch()
  }

  /// 追番 / 取消追番；成功后本地更新按钮状态。
  func toggleFollow() async {
    guard !isUpdatingFollow, let detail = snapshot?.detail else { return }
    let target = !(detail.isFollowed ?? false)
    isUpdatingFollow = true
    do {
      try await service.setFollow(seasonID: detail.id, following: target)
      if var copy = snapshot {
        copy.detail.isFollowed = target
        snapshot = copy
      }
      actionError = nil
    } catch {
      actionError = error.localizedDescription
    }
    isUpdatingFollow = false
  }

  /// 某一集对应的播放条目；内核没有该集时返回 nil。
  ///
  /// `catalogPlayable` 含「cid 为 0、可用 aid/bvid 补」的分支，播放前先补一次 cid。
  func playbackEpisode(for episode: SeasonEpisodeModel) async -> PlaybackEpisode? {
    guard let snapshot, let kernelEpisode = snapshot.episodes[episode.id] else { return nil }
    let resolved: SeasonInfo.Episode
    do {
      resolved = try await service.resolveEpisode(kernelEpisode)
    } catch {
      actionError = error.localizedDescription
      return nil
    }
    return PlaybackEpisode(
      episode: resolved,
      seasonID: snapshot.detail.id,
      seasonType: snapshot.seasonType,
      seasonTitle: snapshot.detail.title
    )
  }

  func clearActionError() { actionError = nil }

  private func fetch() async {
    isLoading = true
    do {
      snapshot = try await service.seasonSnapshot(id: id)
      errorMessage = nil
    } catch {
      // 已有详情时保留，错误用页面顶部的横幅提示。
      errorMessage = error.localizedDescription
    }
    isLoading = false
    hasLoaded = true
  }
}

// MARK: - 预览

#Preview("详情") {
  NavigationStack {
    SeasonDetailView(id: 1, service: PreviewBrowseService())
  }
  .environment(
    \.accountModel,
    AccountModel.preview(.signedIn(AccountSummary(uid: "2", name: "预览账号")))
  )
  .previewArtworkLoader()
}

#Preview("详情 · 错误态") {
  NavigationStack {
    SeasonDetailView(
      id: 1, service: PreviewBrowseService(failureMessage: "网络不可用，请稍后重试"))
  }
  .environment(\.accountModel, AccountModel.preview(.guest))
  .previewArtworkLoader()
}

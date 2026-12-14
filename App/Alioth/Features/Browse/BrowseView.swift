import AliothDesignSystem
import Observation
import SwiftUI

/// 分区页：发现入口。
///
/// 三个区块：静态分区网格、番剧轨道、影视轨道，外加六个番剧分类入口。
/// 数据全部来自真实接口（分区榜 / 番剧索引），失败时给错误态与重试，
/// **不用假数据填充**；直播入口由另一个页面负责，这里不出现。
struct BrowseView: View {
  private let partitions: [PartitionModel]
  @State private var model: BrowseViewModel
  @Environment(\.dynamicTypeSize) private var dynamicTypeSize

  private var categoryColumns: [GridItem] {
    let minimum = dynamicTypeSize.isAccessibilitySize ? 320.0 : 104
    return [GridItem(.adaptive(minimum: minimum), spacing: Spacing.s)]
  }

  init() {
    self.init(service: BrowseServiceAdapter(), partitions: BrowseMapper.partitions)
  }

  init(service: any BrowseService, partitions: [PartitionModel] = BrowseMapper.partitions) {
    self.partitions = partitions
    _model = State(initialValue: BrowseViewModel(service: service))
  }

  var body: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: Spacing.xxl) {
        partitionSection
        liveSection
        bangumiSection
        cinemaSection
        categorySection
      }
      .padding(.horizontal, Spacing.l)
      .padding(.vertical, Spacing.l)
    }
    .navigationTitle("分区")
    .toolbarTitleDisplayMode(.inlineLarge)
    .accountToolbar()
    .refreshable { await model.refreshAll() }
    .task { await model.loadAll() }
  }

  // MARK: - 分区

  private var partitionSection: some View {
    VStack(alignment: .leading, spacing: Spacing.m) {
      sectionHeader("分区", subtitle: "按分区浏览排行榜", more: nil, moreTitle: "")
      NavigationLink(value: Route.partition(rid: 0, title: "全站排行")) {
        HStack(spacing: Spacing.m) {
          Image(systemName: "chart.bar.xaxis")
            .font(.title3)
            .foregroundStyle(Color.accentColor)
          VStack(alignment: .leading, spacing: Spacing.xxs) {
            Text("全站排行")
              .font(.subheadline.weight(.semibold))
              .foregroundStyle(Color.primary)
            Text("全站热门稿件")
              .font(.caption)
              .foregroundStyle(Color.secondary)
          }
          Spacer(minLength: Spacing.s)
          Image(systemName: "chevron.right")
            .font(.caption.weight(.semibold))
            .foregroundStyle(Color.secondary)
        }
        .padding(Spacing.m)
        .frame(minHeight: 56)
        .background(
          Color.accentColor.opacity(0.10),
          in: .rect(cornerRadius: CornerRadius.control, style: .continuous)
        )
        .contentShape(Rectangle())
      }
      .buttonStyle(.plain)

      PartitionView(partitions: partitions) { partition in
        .partition(rid: partition.id, title: partition.title)
      }
    }
  }

  // MARK: - 直播

  private var liveSection: some View {
    VStack(alignment: .leading, spacing: Spacing.m) {
      sectionHeader("直播", subtitle: "正在直播的房间", more: nil, moreTitle: "")
      NavigationLink {
        LiveHomeView()
      } label: {
        HStack(spacing: Spacing.m) {
          Image(systemName: "dot.radiowaves.left.and.right")
            .font(.title3)
            .foregroundStyle(Color.accentColor)
          VStack(alignment: .leading, spacing: Spacing.xxs) {
            Text("直播")
              .font(.subheadline.weight(.semibold))
              .foregroundStyle(Color.primary)
            Text("看看大家正在播什么")
              .font(.caption)
              .foregroundStyle(Color.secondary)
          }
          Spacer(minLength: Spacing.s)
          Image(systemName: "chevron.right")
            .font(.caption.weight(.semibold))
            .foregroundStyle(Color.secondary)
        }
        .padding(Spacing.m)
        .frame(minHeight: 56)
        .background(
          Color.secondary.opacity(0.08),
          in: .rect(cornerRadius: CornerRadius.control, style: .continuous)
        )
        .contentShape(Rectangle())
      }
      .buttonStyle(.plain)
    }
  }

  // MARK: - 番剧 / 影视

  private var bangumiSection: some View {
    VStack(alignment: .leading, spacing: Spacing.m) {
      sectionHeader(
        "番剧", subtitle: "连载与完结动画",
        more: .bangumi(category: 1), moreTitle: "全部")
      rail(model.bangumi, retry: { Task { await model.refreshBangumi() } })
    }
  }

  private var cinemaSection: some View {
    VStack(alignment: .leading, spacing: Spacing.m) {
      sectionHeader(
        "影视", subtitle: "电影",
        more: .bangumi(category: 2), moreTitle: "全部")
      rail(model.cinema, retry: { Task { await model.refreshCinema() } })
    }
  }

  private func rail(_ state: BrowseRailState, retry: @escaping () -> Void) -> some View {
    SeasonRail(
      items: state.items,
      isLoading: state.isLoading,
      errorMessage: state.errorMessage,
      hasLoaded: state.hasLoaded,
      onRetry: retry
    )
  }

  // MARK: - 分类入口

  private var categorySection: some View {
    VStack(alignment: .leading, spacing: Spacing.m) {
      sectionHeader("番剧 / 影视分类", subtitle: nil, more: nil, moreTitle: "")
      LazyVGrid(columns: categoryColumns, spacing: Spacing.s) {
        ForEach(BangumiCategory.all) { category in
          NavigationLink(value: Route.bangumi(category: category.id)) {
            HStack(spacing: Spacing.s) {
              Image(systemName: category.systemImage)
                .font(.footnote)
                .foregroundStyle(Color.accentColor)
                .frame(width: 18)
              Text(verbatim: category.title)
                .font(.subheadline)
                .foregroundStyle(Color.primary)
                .lineLimit(dynamicTypeSize.isAccessibilitySize ? 2 : 1)
              Spacer(minLength: 0)
            }
            .padding(.horizontal, Spacing.m)
            .frame(minHeight: Sizing.minTapTarget)
            .background(
              Color.secondary.opacity(0.08),
              in: .rect(cornerRadius: CornerRadius.control, style: .continuous)
            )
            .contentShape(Rectangle())
          }
          .buttonStyle(.plain)
          .accessibilityLabel(Text(verbatim: category.title))
        }
      }
    }
  }

  // MARK: - 标题行

  private func sectionHeader(
    _ title: String, subtitle: String?, more: Route?, moreTitle: String
  ) -> some View {
    HStack(alignment: .firstTextBaseline, spacing: Spacing.s) {
      VStack(alignment: .leading, spacing: Spacing.xxs) {
        Text(verbatim: title)
          .font(.title3.weight(.semibold))
          .accessibilityAddTraits(.isHeader)
        if let subtitle, !subtitle.isEmpty {
          Text(verbatim: subtitle)
            .font(.footnote)
            .foregroundStyle(Color.secondary)
        }
      }
      Spacer(minLength: Spacing.s)
      if let more, !moreTitle.isEmpty {
        NavigationLink(value: more) {
          HStack(spacing: Spacing.xs) {
            Text(verbatim: moreTitle)
              .font(.subheadline)
            Image(systemName: "chevron.right")
              .font(.caption.weight(.semibold))
          }
          .frame(minHeight: Sizing.minTapTarget)
          .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .foregroundStyle(Color.accentColor)
        .accessibilityLabel(Text(verbatim: moreTitle))
      }
    }
  }
}

// MARK: - 状态

/// 分区页两条轨道的状态。
struct BrowseRailState: Equatable {
  var items: [SeasonCardModel] = []
  var isLoading = false
  var errorMessage: String?
  var hasLoaded = false
}

/// 分区页状态机。只依赖契约 `BrowseService`，预览可注入 mock。
@MainActor
@Observable
final class BrowseViewModel {
  @ObservationIgnored private let service: any BrowseService

  private(set) var bangumi = BrowseRailState()
  private(set) var cinema = BrowseRailState()

  init(service: any BrowseService) {
    self.service = service
  }

  // MARK: - 加载

  func loadAll() async {
    async let bangumiLoad: Void = loadBangumi()
    async let cinemaLoad: Void = loadCinema()
    _ = await (bangumiLoad, cinemaLoad)
  }

  func refreshAll() async {
    async let bangumiLoad: Void = refreshBangumi()
    async let cinemaLoad: Void = refreshCinema()
    _ = await (bangumiLoad, cinemaLoad)
  }

  func loadBangumi() async {
    guard !bangumi.hasLoaded, !bangumi.isLoading else { return }
    await fetchBangumi()
  }

  func loadCinema() async {
    guard !cinema.hasLoaded, !cinema.isLoading else { return }
    await fetchCinema()
  }

  func refreshBangumi() async {
    guard !bangumi.isLoading else { return }
    await fetchBangumi()
  }

  func refreshCinema() async {
    guard !cinema.isLoading else { return }
    await fetchCinema()
  }

  // MARK: - 请求

  private func fetchBangumi() async {
    bangumi.isLoading = true
    do {
      let page = try await service.seasons(category: 1, page: 1, order: 0)
      bangumi.items = page.items
      bangumi.errorMessage = nil
    } catch {
      // 保留已有内容，错误显示在轨道下方，可重试。
      bangumi.errorMessage = error.localizedDescription
    }
    bangumi.isLoading = false
    bangumi.hasLoaded = true
  }

  private func fetchCinema() async {
    cinema.isLoading = true
    do {
      let page = try await service.seasons(category: 2, page: 1, order: 0)
      cinema.items = page.items
      cinema.errorMessage = nil
    } catch {
      cinema.errorMessage = error.localizedDescription
    }
    cinema.isLoading = false
    cinema.hasLoaded = true
  }
}

// MARK: - 预览

/// `#Preview` 用的 mock：完全脱离内核，数据都是示例。
@MainActor
final class PreviewBrowseService: BrowseService, SeasonDetailProviding {
  var rankingItems: [VideoCardModel]
  /// 非 nil 时所有请求都抛出该文案，用于预览错误态。
  var failureMessage: String?

  init(rankingItems: [VideoCardModel] = PreviewFixtures.videos, failureMessage: String? = nil) {
    self.rankingItems = rankingItems
    self.failureMessage = failureMessage
  }

  func ranking(partition: Int64) async throws -> [VideoCardModel] {
    try failIfNeeded()
    return rankingItems
  }

  func seasons(category: Int, page: Int, order: Int) async throws -> SeasonPage {
    try failIfNeeded()
    return SeasonPage(items: Self.cards(category: category), nextPage: nil)
  }

  func seasonSnapshot(id: Int64) async throws -> SeasonPlaybackSnapshot {
    try failIfNeeded()
    return SeasonPlaybackSnapshot(
      detail: Self.detail(id: id), episodes: [:], seasonType: 1)
  }

  func setFollow(seasonID: Int64, following: Bool) async throws {
    try failIfNeeded()
  }

  func resolveEpisode(_ episode: SeasonInfo.Episode) async throws -> SeasonInfo.Episode {
    episode
  }

  private func failIfNeeded() throws {
    if let failureMessage { throw ServiceError(failureMessage) }
  }

  private static func cards(category: Int) -> [SeasonCardModel] {
    let names = ["示例作品一", "示例作品二", "示例作品三", "示例作品四", "示例作品五", "示例作品六"]
    return names.enumerated().map { index, name in
      SeasonCardModel(
        id: Int64(category * 100 + index + 1),
        title: name,
        coverURL: PreviewFixtures.artworkURLs[index % PreviewFixtures.artworkURLs.count],
        subtitle: index.isMultiple(of: 2) ? "更新至第 \(index + 1) 话" : "全 \(index + 12) 集",
        badge: index == 0 ? "会员专享" : nil,
        labels: [index.isMultiple(of: 2) ? "连载中" : "已完结"]
      )
    }
  }

  private static func detail(id: Int64) -> SeasonDetailModel {
    let episodes = (1...8).map { index in
      SeasonEpisodeModel(
        id: Int64(index),
        title: "第 \(index) 话",
        duration: 1_440,
        isPlayable: index != 4,
        accessReason: index == 4 ? "此集暂不可播放" : nil
      )
    }
    return SeasonDetailModel(
      id: id,
      title: "示例番剧标题",
      subtitle: "示例季标题",
      coverURL: PreviewFixtures.artworkURLs[1],
      summary: "这是一段示例简介，用来检查长文本的换行与展开；预览不联网，也不代表任何真实作品。",
      rating: SeasonRatingModel(score: 9.2, count: 12_345),
      styles: ["奇幻", "冒险"],
      areas: ["日本"],
      badge: "会员专享",
      views: 1_234_567,
      groups: [SeasonGroupModel(id: 0, title: "正片", episodes: episodes)],
      restriction: nil,
      isFollowed: false
    )
  }
}

#Preview("分区页") {
  NavigationStack {
    BrowseView(
      service: PreviewBrowseService(),
      partitions: [
        PartitionModel(id: 0, title: "全部分区", systemImage: "square.grid.2x2"),
        PartitionModel(id: 1, title: "动画", systemImage: "sparkles.tv"),
        PartitionModel(id: 13, title: "番剧", systemImage: "tv"),
        PartitionModel(id: 167, title: "国创", systemImage: "paintpalette"),
        PartitionModel(id: 3, title: "音乐", systemImage: "music.note"),
        PartitionModel(id: 129, title: "舞蹈", systemImage: "figure.dance"),
        PartitionModel(id: 4, title: "游戏", systemImage: "gamecontroller"),
        PartitionModel(id: 36, title: "知识", systemImage: "book"),
        PartitionModel(id: 188, title: "科技", systemImage: "cpu"),
        PartitionModel(id: 234, title: "运动", systemImage: "figure.run"),
        PartitionModel(id: 181, title: "影视", systemImage: "film"),
        PartitionModel(id: 177, title: "纪录片", systemImage: "camera"),
      ]
    )
    .navigationDestination(for: Route.self) { route in
      Text(verbatim: "\(route)")
    }
  }
  .previewArtworkLoader()
}

#Preview("分区页 · 错误态") {
  NavigationStack {
    BrowseView(
      service: PreviewBrowseService(failureMessage: "网络不可用，请稍后重试"),
      partitions: [
        PartitionModel(id: 0, title: "全部分区", systemImage: "square.grid.2x2"),
        PartitionModel(id: 1, title: "动画", systemImage: "sparkles.tv"),
        PartitionModel(id: 13, title: "番剧", systemImage: "tv"),
      ]
    )
    .navigationDestination(for: Route.self) { route in
      Text(verbatim: "\(route)")
    }
  }
  .previewArtworkLoader()
}

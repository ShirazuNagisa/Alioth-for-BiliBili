import AliothDesignSystem
import Observation
import SwiftUI

/// 番剧 / 影视索引页。
///
/// - 不带分类进入（从分区页「番剧 / 影视」进入）：六个分类各一条横向海报轨道；
/// - 带分类进入（`Route.bangumi(category:)`）：该分类的竖向海报网格，滚动到底翻页。
///
/// 数据源是内核 `/pgc/season/index/result`（`category` = `season_type`），
/// 不混入任何本地假数据。
struct BangumiView: View {
  let category: Int?

  @State private var model: BangumiViewModel
  @Environment(\.dynamicTypeSize) private var dynamicTypeSize

  private var posterColumns: [GridItem] {
    let minimum = dynamicTypeSize.isAccessibilitySize ? 320.0 : 132
    return [GridItem(.adaptive(minimum: minimum), spacing: Spacing.l)]
  }

  init(category: Int? = nil) {
    self.init(category: category, service: BrowseServiceAdapter())
  }

  init(category: Int? = nil, service: any BrowseService) {
    self.category = category
    _model = State(initialValue: BangumiViewModel(service: service, category: category))
  }

  var body: some View {
    Group {
      if category != nil {
        categoryFeed()
      } else {
        allCategories
      }
    }
    .navigationTitle(navigationTitle)
    .toolbarTitleDisplayMode(.inlineLarge)
    .refreshable { await model.refreshVisible() }
    .task { await model.loadVisible() }
  }

  private var navigationTitle: String {
    guard let category, let entry = BangumiCategory.find(category) else { return "番剧" }
    return entry.title
  }

  // MARK: - 六个分类

  private var allCategories: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: Spacing.xl) {
        ForEach(BangumiCategory.all) { entry in
          let state = model.state(entry.id)
          VStack(alignment: .leading, spacing: Spacing.s) {
            HStack(alignment: .firstTextBaseline) {
              Text(verbatim: entry.title)
                .font(.title3.weight(.semibold))
                .accessibilityAddTraits(.isHeader)
              Spacer(minLength: Spacing.s)
              NavigationLink(value: Route.bangumi(category: entry.id)) {
                HStack(spacing: Spacing.xs) {
                  Text("全部")
                    .font(.subheadline)
                  Image(systemName: "chevron.right")
                    .font(.caption.weight(.semibold))
                }
                .frame(minHeight: Sizing.minTapTarget)
                .contentShape(Rectangle())
              }
              .buttonStyle(.plain)
              .foregroundStyle(Color.accentColor)
              .accessibilityLabel(Text("全部\(entry.title)"))
            }

            SeasonRail(
              items: state.items,
              isLoading: state.isLoading,
              errorMessage: state.errorMessage,
              hasLoaded: state.hasLoaded,
              onRetry: { Task { await model.refresh(entry.id) } }
            )
          }
          // 轨道出现在屏幕上才发请求：六条轨道互不阻塞。
          .task { await model.loadIfNeeded(entry.id) }
        }
      }
      .padding(.horizontal, Spacing.l)
      .padding(.vertical, Spacing.l)
    }
  }

  // MARK: - 单分类

  private func categoryFeed() -> some View {
    ScrollView {
      VStack(alignment: .leading, spacing: Spacing.l) {
        if model.feed.items.isEmpty && (model.feed.isLoading || !model.feed.hasLoaded) {
          skeletonGrid
        } else if model.feed.items.isEmpty, let message = model.feed.errorMessage {
          failureState(message)
        } else if model.feed.items.isEmpty {
          ContentUnavailableView("暂无内容", systemImage: "tv")
        } else {
          grid
          footer
        }
      }
      .padding(.horizontal, Spacing.l)
      .padding(.vertical, Spacing.l)
    }
  }

  private var skeletonGrid: some View {
    LazyVGrid(columns: posterColumns, spacing: Spacing.l) {
      ForEach(0..<9, id: \.self) { _ in
        SeasonPosterCardSkeleton(width: nil)
      }
    }
    .accessibilityHidden(true)
  }

  private var grid: some View {
    LazyVGrid(columns: posterColumns, spacing: Spacing.l) {
      ForEach(model.feed.items) { item in
        NavigationLink(value: Route.season(id: item.id)) {
          SeasonPosterCard(model: item, width: nil)
        }
        .buttonStyle(.plain)
        .onAppear {
          guard item.id == model.feed.items.last?.id else { return }
          Task { await model.loadMoreFeed() }
        }
      }
    }
  }

  @ViewBuilder private var footer: some View {
    if let message = model.feed.errorMessage {
      VStack(spacing: Spacing.s) {
        Text(message)
          .font(.footnote)
          .foregroundStyle(Color.secondary)
          .multilineTextAlignment(.center)
        Button("重试") { Task { await model.refreshFeed() } }
      }
      .padding(.vertical, Spacing.l)
      .frame(maxWidth: .infinity)
    } else if model.isLoadingMore {
      ProgressView()
        .padding(.vertical, Spacing.l)
        .frame(maxWidth: .infinity)
    } else if model.nextPage == nil {
      Text("没有更多了")
        .font(.footnote)
        .foregroundStyle(Color.secondary)
        .padding(.vertical, Spacing.l)
        .frame(maxWidth: .infinity)
    }
  }

  private func failureState(_ message: String) -> some View {
    ContentUnavailableView {
      Label("无法加载索引", systemImage: "wifi.exclamationmark")
    } description: {
      Text(message)
    } actions: {
      Button("重试") { Task { await model.refreshFeed() } }
    }
  }
}

// MARK: - 状态

/// 番剧索引状态机。
///
/// 同时服务两种布局：六条横向轨道（每条独立加载）与单分类网格（分页加载）。
@MainActor
@Observable
final class BangumiViewModel {
  @ObservationIgnored private let service: any BrowseService
  @ObservationIgnored private let category: Int?

  /// 分类 id → 轨道状态。
  private(set) var rails: [Int: BrowseRailState] = [:]
  /// 单分类网格状态。
  private(set) var feed = BrowseRailState()
  /// 单分类的下一个页码；nil 表示没有更多。
  private(set) var nextPage: Int?
  private(set) var isLoadingMore = false

  private var feedPage = 0

  init(service: any BrowseService, category: Int?) {
    self.service = service
    self.category = category
  }

  func state(_ category: Int) -> BrowseRailState {
    rails[category] ?? BrowseRailState()
  }

  // MARK: - 页面生命周期

  /// 首屏加载：单分类拉第 1 页；六条轨道各自由 `.task` 触发，这里不重复请求。
  func loadVisible() async {
    guard category != nil else { return }
    await loadFeed()
  }

  func refreshVisible() async {
    if category != nil {
      await refreshFeed()
    } else {
      for entry in BangumiCategory.all {
        await refresh(entry.id)
      }
    }
  }

  // MARK: - 轨道

  /// 某条轨道首次出现时加载。
  func loadIfNeeded(_ category: Int) async {
    let current = state(category)
    guard !current.hasLoaded, !current.isLoading else { return }
    if rails[category] == nil { rails[category] = current }
    rails[category]?.isLoading = true
    do {
      let page = try await service.seasons(category: category, page: 1, order: 0)
      rails[category]?.items = page.items
      rails[category]?.errorMessage = nil
    } catch {
      rails[category]?.errorMessage = error.localizedDescription
    }
    rails[category]?.isLoading = false
    rails[category]?.hasLoaded = true
  }

  /// 轨道重试 / 下拉刷新。
  func refresh(_ category: Int) async {
    guard !state(category).isLoading else { return }
    if rails[category] == nil { rails[category] = BrowseRailState() }
    rails[category]?.isLoading = true
    do {
      let page = try await service.seasons(category: category, page: 1, order: 0)
      rails[category]?.items = page.items
      rails[category]?.errorMessage = nil
    } catch {
      rails[category]?.errorMessage = error.localizedDescription
    }
    rails[category]?.isLoading = false
    rails[category]?.hasLoaded = true
  }

  // MARK: - 单分类

  func loadFeed() async {
    guard feedPage == 0, !feed.isLoading else { return }
    await fetch(page: 1, replacing: true)
  }

  func refreshFeed() async {
    guard !feed.isLoading, !isLoadingMore else { return }
    await fetch(page: 1, replacing: true)
  }

  func loadMoreFeed() async {
    guard let next = nextPage, !feed.isLoading, !isLoadingMore else { return }
    isLoadingMore = true
    await fetch(page: next, replacing: false)
    isLoadingMore = false
  }

  private func fetch(page: Int, replacing: Bool) async {
    guard let category else { return }
    feed.isLoading = replacing
    do {
      let result = try await service.seasons(category: category, page: page, order: 0)
      if replacing {
        feed.items = result.items
      } else {
        // 服务端偶尔跨页重复，按 season_id 去重。
        var seen = Set(feed.items.map(\.id))
        feed.items.append(contentsOf: result.items.filter { seen.insert($0.id).inserted })
      }
      feed.errorMessage = nil
      nextPage = result.nextPage
      feedPage = page
    } catch {
      // 翻页失败不清空已有内容，页脚给重试。
      feed.errorMessage = error.localizedDescription
    }
    feed.isLoading = false
    feed.hasLoaded = true
  }
}

// MARK: - 预览

#Preview("番剧 · 六分类") {
  NavigationStack {
    BangumiView(service: PreviewBrowseService())
      .navigationDestination(for: Route.self) { route in
        Text(verbatim: "\(route)")
      }
  }
  .previewArtworkLoader()
}

#Preview("番剧 · 单分类") {
  NavigationStack {
    BangumiView(category: 5, service: PreviewBrowseService())
      .navigationDestination(for: Route.self) { route in
        Text(verbatim: "\(route)")
      }
  }
  .previewArtworkLoader()
}

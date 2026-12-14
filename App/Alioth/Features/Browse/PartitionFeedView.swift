import AliothDesignSystem
import Observation
import SwiftUI

/// 单个分区的排行榜（内核 `/x/web-interface/ranking/v2`）。
///
/// 内核只返回服务端排序的一页，这里不做本地分页；加载、错误、空态都给明确出口。
struct PartitionFeedView: View {
  let rid: Int64
  let title: String

  @State private var model: PartitionFeedViewModel

  private let columns = [GridItem(.adaptive(minimum: Sizing.cardMinWidth), spacing: Spacing.l)]

  init(rid: Int64, title: String) {
    self.init(rid: rid, title: title, service: BrowseServiceAdapter())
  }

  init(rid: Int64, title: String, service: any BrowseService) {
    self.rid = rid
    self.title = title
    _model = State(initialValue: PartitionFeedViewModel(partition: rid, service: service))
  }

  var body: some View {
    ScrollView {
      content
        .padding(.horizontal, Spacing.l)
        .padding(.vertical, Spacing.l)
    }
    .navigationTitle(title)
    .navigationBarTitleDisplayMode(.inline)
    .refreshable { await model.refresh() }
    .task { await model.load() }
  }

  @ViewBuilder private var content: some View {
    if model.items.isEmpty && (model.isLoading || !model.hasLoaded) {
      skeletonGrid
    } else if model.items.isEmpty, let message = model.errorMessage {
      failureState(message)
    } else if model.items.isEmpty {
      ContentUnavailableView("暂无排行数据", systemImage: "chart.bar.xaxis")
    } else {
      grid
      footer
    }
  }

  private var skeletonGrid: some View {
    LazyVGrid(columns: columns, spacing: Spacing.l) {
      ForEach(0..<6, id: \.self) { _ in
        VideoCardSkeleton()
      }
    }
    .accessibilityHidden(true)
  }

  private var grid: some View {
    LazyVGrid(columns: columns, spacing: Spacing.l) {
      ForEach(model.items) { item in
        card(item)
      }
    }
  }

  @ViewBuilder private func card(_ item: VideoCardModel) -> some View {
    // `bvid` 不合法（例如移动端流里的原始 URI）时不提供目的地，避免构造坏路由。
    if VideoCardMapper.opensVideoDetail(bvid: item.bvid) {
      NavigationLink(value: Route.video(bvid: item.bvid, cid: item.cid)) {
        VideoCard(model: item)
      }
      .buttonStyle(.plain)
    } else {
      VideoCard(model: item)
    }
  }

  @ViewBuilder private var footer: some View {
    if let message = model.errorMessage {
      VStack(spacing: Spacing.s) {
        Text(message)
          .font(.footnote)
          .foregroundStyle(Color.secondary)
          .multilineTextAlignment(.center)
        Button("重试") { Task { await model.refresh() } }
      }
      .padding(.vertical, Spacing.l)
      .frame(maxWidth: .infinity)
    } else {
      Text("共 \(model.items.count) 个视频")
        .font(.footnote)
        .foregroundStyle(Color.secondary)
        .padding(.vertical, Spacing.l)
        .frame(maxWidth: .infinity)
    }
  }

  private func failureState(_ message: String) -> some View {
    ContentUnavailableView {
      Label("无法加载排行", systemImage: "wifi.exclamationmark")
    } description: {
      Text(message)
    } actions: {
      Button("重试") { Task { await model.refresh() } }
    }
  }
}

// MARK: - 状态

/// 分区榜状态机。只依赖契约 `BrowseService`，预览可注入 mock。
@MainActor
@Observable
final class PartitionFeedViewModel {
  let partition: Int64
  @ObservationIgnored private let service: any BrowseService

  private(set) var items: [VideoCardModel] = []
  private(set) var isLoading = false
  private(set) var errorMessage: String?
  /// 已经完成过一次加载尝试；首屏未加载时铺骨架。
  private(set) var hasLoaded = false

  init(partition: Int64, service: any BrowseService) {
    self.partition = partition
    self.service = service
  }

  /// 首次加载（已加载过就不重复拉）。
  func load() async {
    guard !hasLoaded, !isLoading else { return }
    await fetch()
  }

  /// 下拉刷新 / 错误重试。
  func refresh() async {
    guard !isLoading else { return }
    await fetch()
  }

  private func fetch() async {
    isLoading = true
    defer {
      isLoading = false
      hasLoaded = true
    }
    do {
      items = try await service.ranking(partition: partition)
      errorMessage = nil
    } catch {
      // 请求失败保留已有内容，只在页脚显示可重试的错误。
      errorMessage = error.localizedDescription
    }
  }
}

// MARK: - 预览

#Preview("排行 · 有内容") {
  NavigationStack {
    PartitionFeedView(rid: 1, title: "动画", service: PreviewBrowseService())
  }
  .previewArtworkLoader()
}

#Preview("排行 · 空态") {
  NavigationStack {
    PartitionFeedView(rid: 999, title: "未知分区", service: PreviewBrowseService(rankingItems: []))
  }
  .previewArtworkLoader()
}

import AliothDesignSystem
import Observation
import SwiftUI

/// 直播首页：推荐直播间双列网格 + 可选的上级分区 chips。
///
/// 数据全部来自内核真实接口（`BiliAPI.rooms(area:child:page:)`）；分区 chips 来自
/// 移动端两级分区树，需要授权，取不到就整行隐藏，**不伪造分区**。
struct LiveHomeView: View {
  @State private var model: LiveHomeViewModel
  @Environment(\.accessibilityDifferentiateWithoutColor) private var differentiate
  @Environment(\.colorSchemeContrast) private var contrast
  @Environment(\.dynamicTypeSize) private var dynamicTypeSize

  private var columns: [GridItem] {
    let minimum = dynamicTypeSize.isAccessibilitySize ? 360.0 : Sizing.cardMinWidth
    return [GridItem(.adaptive(minimum: minimum), spacing: Spacing.l)]
  }

  init() {
    _model = State(initialValue: LiveHomeViewModel(service: LiveServiceAdapter()))
  }

  /// `#Preview` / 注入用：不碰内核。
  init(service: any LiveService) {
    _model = State(initialValue: LiveHomeViewModel(service: service))
  }

  var body: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: Spacing.l) {
        if !model.areas.isEmpty { areaChips }
        content
      }
      .padding(.vertical, Spacing.l)
    }
    .navigationTitle("直播")
    .toolbarTitleDisplayMode(.inlineLarge)
    .accountToolbar()
    .refreshable { await model.refresh() }
    .task { await model.load() }
  }

  // MARK: - 分区 chips

  private var areaChips: some View {
    ScrollView(.horizontal) {
      HStack(spacing: Spacing.s) {
        chip(title: "推荐", selected: model.selectedArea == nil) {
          Task { await model.selectArea(nil) }
        }
        // 服务端的一级分区里也可能有「推荐」；顶部已经有同名入口，避免重复。
        ForEach(model.areas.filter { $0.name != "推荐" }) { area in
          chip(title: area.name, selected: model.selectedArea == area.parent) {
            Task { await model.selectArea(area.parent) }
          }
        }
      }
      .padding(.horizontal, Spacing.l)
    }
    .scrollIndicators(.hidden)
  }

  private func chip(title: String, selected: Bool, action: @escaping () -> Void) -> some View {
    Button(action: action) {
      Text(verbatim: title)
        .font(.subheadline)
        .lineLimit(1)
        .foregroundStyle(selected ? Color.accentColor : Color.primary)
        .padding(.horizontal, Spacing.m)
        .padding(.vertical, Spacing.s)
        .background(
          selected
            ? Color.accentColor.opacity(contrast == .increased ? 0.28 : 0.15)
            : Color.secondary.opacity(contrast == .increased ? 0.22 : 0.12),
          in: Capsule())
        .overlay {
          if selected, differentiate {
            Capsule().strokeBorder(Color.primary, lineWidth: 2)
          }
        }
        .contentShape(Capsule())
        .frame(minHeight: Sizing.minTapTarget)
    }
    .buttonStyle(.plain)
    .accessibilityAddTraits(selected ? .isSelected : [])
  }

  // MARK: - 内容

  @ViewBuilder private var content: some View {
    if model.items.isEmpty && (model.isLoading || !model.hasLoaded) {
      skeletonGrid
    } else if model.items.isEmpty, let message = model.errorMessage {
      failureState(message)
    } else if model.items.isEmpty {
      ContentUnavailableView {
        Label("暂无直播", systemImage: "dot.radiowaves.left.and.right")
      } description: {
        Text("稍后下拉刷新再试试。")
      }
    } else {
      grid
      footer
    }
  }

  private var skeletonGrid: some View {
    LazyVGrid(columns: columns, spacing: Spacing.l) {
      ForEach(0..<6, id: \.self) { _ in
        VideoCardSkeleton(showsAvatar: false)
      }
    }
    .padding(.horizontal, Spacing.l)
    .accessibilityHidden(true)
  }

  private var grid: some View {
    LazyVGrid(columns: columns, spacing: Spacing.l) {
      ForEach(model.items) { room in
        NavigationLink {
          LiveRoomView(roomID: room.id)
        } label: {
          LiveRoomCard(model: room)
        }
        .buttonStyle(.plain)
        .onAppear {
          guard room.id == model.items.last?.id else { return }
          Task { await model.loadMore() }
        }
      }
    }
    .padding(.horizontal, Spacing.l)
  }

  @ViewBuilder private var footer: some View {
    if model.isLoadingMore {
      ProgressView()
        .padding(.vertical, Spacing.l)
        .frame(maxWidth: .infinity)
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
    } else if model.isFinished {
      Text("没有更多了")
        .font(.footnote)
        .foregroundStyle(Color.secondary)
        .padding(.vertical, Spacing.l)
        .frame(maxWidth: .infinity)
    }
  }

  private func failureState(_ message: String) -> some View {
    ContentUnavailableView {
      Label("无法加载直播", systemImage: "wifi.exclamationmark")
    } description: {
      Text(message)
    } actions: {
      Button("重试") { Task { await model.refresh() } }
    }
  }
}

// MARK: - 卡片

/// 直播间卡片：16:9 封面 + 标题 + 主播名。
///
/// 目录接口不返回开播状态，所以卡片上不加「直播中」角标——不伪造状态。
private struct LiveRoomCard: View {
  let model: LiveRoomModel

  var body: some View {
    VStack(alignment: .leading, spacing: Spacing.s) {
      ArtworkImage(url: model.coverURL, placeholderSystemImage: "dot.radiowaves.left.and.right")
        .aspectRatio(Sizing.coverAspectRatio, contentMode: .fit)
        .clipShape(ConcentricRectangle(corners: .concentric(minimum: .fixed(CornerRadius.card))))
      VStack(alignment: .leading, spacing: Spacing.xxs) {
        Text(model.title)
          .font(.subheadline)
          .foregroundStyle(Color.primary)
          .lineLimit(2)
          .multilineTextAlignment(.leading)
        if let anchorName = model.anchorName {
          Text(anchorName)
            .font(.caption)
            .foregroundStyle(Color.secondary)
            .lineLimit(1)
        }
      }
    }
    .contentShape(Rectangle())
    .accessibilityElement(children: .combine)
    .accessibilityLabel(Text(verbatim: accessibilityText))
  }

  private var accessibilityText: String {
    [model.title, model.anchorName ?? ""].filter { !$0.isEmpty }.joined(separator: " · ")
  }
}

// MARK: - 状态机

/// 直播首页状态机。只依赖契约 `LiveService`，`#Preview` 可以用 mock 完全脱离内核。
///
/// 分页语义：第一页固定为 1，之后只用服务端返回的 `nextPage`；
/// 下拉刷新 / 切换分区会开启新一代请求，旧请求回来时只丢弃、不覆盖新结果。
@MainActor
@Observable
final class LiveHomeViewModel {
  @ObservationIgnored private let service: any LiveService

  private(set) var items: [LiveRoomModel] = []
  private(set) var areas: [LiveAreaModel] = []
  /// 选中的一级分区；nil 表示推荐流。
  private(set) var selectedArea: Int?
  private(set) var isLoading = false
  private(set) var isLoadingMore = false
  private(set) var isFinished = false
  /// 已经完成过一次加载尝试；首屏未加载时铺骨架。
  private(set) var hasLoaded = false
  private(set) var errorMessage: String?

  private var nextPage: Int? = 1
  private var generation = 0

  init(service: any LiveService) {
    self.service = service
  }

  // MARK: - 加载

  /// 首次进入：分区与第一页并发，分区失败不影响房间列表。
  func load() async {
    guard !hasLoaded, !isLoading else { return }
    let areaTask = Task { await loadAreas() }
    await load(reset: true)
    _ = await areaTask.value
  }

  /// 下拉刷新 / 错误重试。分区曾经取不到时顺带重试一次。
  func refresh() async {
    let areaTask = areas.isEmpty ? Task { await loadAreas() } : nil
    await load(reset: true)
    if let areaTask { _ = await areaTask.value }
  }

  /// 滚动到底追加下一页。
  func loadMore() async {
    guard hasLoaded, !isLoading, !isLoadingMore, !isFinished, nextPage != nil else { return }
    await load(reset: false)
  }

  /// 切换一级分区（nil = 推荐）。同步清空列表，先回到骨架态。
  func selectArea(_ parent: Int?) async {
    guard parent != selectedArea else { return }
    selectedArea = parent
    items = []
    errorMessage = nil
    isFinished = false
    hasLoaded = false
    await load(reset: true)
  }

  // MARK: - 私有

  /// 一级分区需要移动端授权：失败就把 chips 藏起来，不影响房间列表。
  private func loadAreas() async {
    areas = (try? await service.areas()) ?? []
  }

  private func load(reset: Bool) async {
    generation &+= 1
    let token = generation
    if reset {
      isLoading = true
      errorMessage = nil
    } else {
      isLoadingMore = true
    }
    defer {
      if token == generation {
        isLoading = false
        isLoadingMore = false
      }
    }

    do {
      let pageNumber = reset ? 1 : (nextPage ?? 1)
      let result: LiveRoomPage
      if let area = selectedArea {
        result = try await service.rooms(parent: area, page: pageNumber)
      } else {
        result = try await service.recommended(page: pageNumber)
      }
      guard token == generation else { return }
      apply(result, reset: reset)
    } catch {
      guard token == generation else { return }
      errorMessage = error.localizedDescription
      // 失败也算「尝试过」，把首屏骨架换成错误态。
      hasLoaded = true
    }
  }

  private func apply(_ page: LiveRoomPage, reset: Bool) {
    if reset {
      items = page.items
    } else {
      // 服务端偶尔会重复上一页尾部，按房间号去重后再追加。
      var seen = Set(items.map(\.id))
      items.append(contentsOf: page.items.filter { seen.insert($0.id).inserted })
    }
    nextPage = page.nextPage
    isFinished = page.nextPage == nil
    hasLoaded = true
    errorMessage = nil
  }
}

// MARK: - 预览

@MainActor
private final class PreviewLiveService: LiveService {
  private let roomsPage: LiveRoomPage
  private let areaList: [LiveAreaModel]

  init(rooms: LiveRoomPage, areas: [LiveAreaModel] = []) {
    self.roomsPage = rooms
    self.areaList = areas
  }

  func recommended(page: Int) async throws -> LiveRoomPage { roomsPage }
  func rooms(parent: Int, page: Int) async throws -> LiveRoomPage { roomsPage }
  func areas() async throws -> [LiveAreaModel] { areaList }
}

private enum LiveHomePreviewData {
  static let rooms: [LiveRoomModel] = (0..<6).map { index in
    LiveRoomModel(
      id: Int64(index + 1),
      title: "示例直播间 \(index + 1) · 标题会自动折到第二行",
      anchorName: "主播 \(index + 1)",
      coverURL: PreviewFixtures.artworkURLs[index % PreviewFixtures.artworkURLs.count]
    )
  }

  static let areas = [
    LiveAreaModel(parent: 1, name: "网游"),
    LiveAreaModel(parent: 2, name: "手游"),
    LiveAreaModel(parent: 3, name: "娱乐"),
    LiveAreaModel(parent: 6, name: "电台"),
  ]
}

#Preview("直播首页") {
  NavigationStack {
    LiveHomeView(
      service: PreviewLiveService(
        rooms: LiveRoomPage(items: LiveHomePreviewData.rooms, nextPage: nil),
        areas: LiveHomePreviewData.areas
      )
    )
  }
  .environment(\.accountModel, AccountModel.preview(.guest))
  .previewArtworkLoader()
}

#Preview("直播首页 · 分区不可用") {
  NavigationStack {
    LiveHomeView(
      service: PreviewLiveService(
        rooms: LiveRoomPage(items: LiveHomePreviewData.rooms, nextPage: nil))
    )
  }
  .environment(\.accountModel, AccountModel.preview(.guest))
  .previewArtworkLoader()
}

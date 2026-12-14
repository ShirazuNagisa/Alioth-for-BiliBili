import AliothDesignSystem
import SwiftUI

/// 搜索根页：空态（默认词 / 历史 / 热搜 / 建议词）+ 分域分页结果。
///
/// 数据只依赖契约 `SearchService`，真实实现见 `SearchServiceAdapter`；
/// `#Preview` 用 mock，不碰内核。路由目的地由外层 `TabStack` 统一注册，
/// 本页只用 `NavigationLink(value:)` 与 `Link`，不重复注册 `navigationDestination`。
struct SearchView: View {
  @State private var model: SearchViewModel
  @Environment(\.dynamicTypeSize) private var dynamicTypeSize

  /// 真实入口：进页时才创建适配器。
  init() {
    _model = State(initialValue: SearchViewModel(service: SearchServiceAdapter()))
  }

  /// `#Preview` / 注入用：不碰内核。
  init(service: any SearchService) {
    _model = State(initialValue: SearchViewModel(service: service))
  }

  /// 预览宿主用：把已完成首次提交的模型原样接管。
  init(model: SearchViewModel) {
    _model = State(initialValue: model)
  }

  var body: some View {
    @Bindable var model = model
    content
      .navigationTitle("搜索")
      .toolbarTitleDisplayMode(.inlineLarge)
      .accountToolbar()
      .searchable(
        text: $model.query,
        placement: .navigationBarDrawer(displayMode: .always),
        prompt: Text("搜索视频、UP 主、番剧…")
      )
      .onSubmit(of: .search) { model.submit() }
      // 清空搜索框（系统清除按钮）后回到空态，不把上一次结果留在屏幕上。
      .onChange(of: model.query) { _, value in
        guard value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
          !model.keyword.isEmpty
        else { return }
        model.cancelSearch()
      }
      .task { await model.bootstrap() }
      .task(id: model.query) { await model.loadSuggestions() }
      .sensoryFeedback(.selection, trigger: model.scope)
      .alert("无法保存搜索历史", isPresented: historyIssueBinding) {
        Button("好", role: .cancel) { model.clearHistoryIssue() }
      } message: {
        Text(verbatim: model.historyIssue ?? "")
      }
  }

  // MARK: - 页面切换

  @ViewBuilder private var content: some View {
    if model.isIdle {
      idleContent
    } else {
      resultsContent
    }
  }

  /// 正在输入但还没提交：只显示建议词，历史 / 热搜让位给键盘。
  private var isTyping: Bool {
    !model.query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
  }

  // MARK: - 空态

  @ViewBuilder private var idleContent: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: Spacing.xl) {
        if isTyping {
          if model.suggestions.isEmpty {
            typingHint
          } else {
            suggestionsSection
          }
        } else {
          if let word = model.defaultWord {
            defaultWordSection(word)
          }
          if !model.history.isEmpty {
            historySection
          }
          if !model.trends.isEmpty {
            trendSection
          }
          if model.isBootstrapping, model.history.isEmpty, model.trends.isEmpty {
            ProgressView()
              .frame(maxWidth: .infinity)
              .padding(.vertical, Spacing.xxl)
          } else if !model.isBootstrapping, model.defaultWord == nil,
            model.history.isEmpty, model.trends.isEmpty
          {
            emptyIdle
          }
        }
      }
      .padding(.horizontal, Spacing.l)
      .padding(.vertical, Spacing.l)
      .frame(maxWidth: .infinity, alignment: .leading)
    }
    .scrollDismissesKeyboard(.interactively)
    .refreshable { await model.refresh() }
  }

  private var emptyIdle: some View {
    ContentUnavailableView {
      Label { Text(verbatim: "搜索") } icon: { Image(systemName: "magnifyingglass") }
    } description: {
      Text("输入关键词搜索视频、UP 主、番剧与直播。")
    }
  }

  private func defaultWordSection(_ word: String) -> some View {
    VStack(alignment: .leading, spacing: Spacing.s) {
      SearchSectionHeader(title: "推荐搜索")
      SearchChip(title: word, systemImage: "sparkles") { model.submit(word) }
    }
  }

  private var historySection: some View {
    VStack(alignment: .leading, spacing: Spacing.s) {
      SearchSectionHeader(title: "搜索历史", actionTitle: "清空") {
        model.clearHistory()
      }
      SearchChipFlow(spacing: Spacing.s) {
        ForEach(model.history, id: \.self) { word in
          SearchChip(title: word, systemImage: "clock") { model.submit(word) }
            .contextMenu {
              Button("从历史中移除", role: .destructive) { model.removeHistory(word) }
            }
        }
      }
    }
  }

  private var trendSection: some View {
    VStack(alignment: .leading, spacing: Spacing.s) {
      SearchSectionHeader(title: "热搜榜")
      let rows = Array(model.trends.prefix(10))
      VStack(spacing: 0) {
        ForEach(rows.indices, id: \.self) { index in
          let trend = rows[index]
          Button {
            model.submit(trend.keyword)
          } label: {
            HStack(spacing: Spacing.m) {
              Text(verbatim: "\(index + 1)")
                .font(.subheadline.weight(.semibold))
                .monospacedDigit()
                .foregroundStyle(index < 3 ? Color.accentColor : Color.secondary)
                .frame(minWidth: 24, alignment: .leading)
              Text(verbatim: trend.title)
                .font(.subheadline)
                .foregroundStyle(Color.primary)
                .lineLimit(dynamicTypeSize.isAccessibilitySize ? 3 : 2)
              Spacer(minLength: 0)
              if trend.keyword != trend.title {
                Text(verbatim: trend.keyword)
                  .font(.caption)
                  .foregroundStyle(Color.secondary)
                  .lineLimit(1)
              }
            }
            .frame(minHeight: Sizing.minTapTarget)
            .contentShape(Rectangle())
          }
          .buttonStyle(.plain)
          .accessibilityLabel(Text(verbatim: "\(index + 1) \(trend.title)"))
          if index < rows.count - 1 {
            Divider().padding(.leading, 32)
          }
        }
      }
    }
  }

  private var typingHint: some View {
    Button { model.submit() } label: {
      HStack(spacing: Spacing.m) {
        Image(systemName: "magnifyingglass")
          .foregroundStyle(Color.secondary)
        Text(verbatim: "搜索「\(model.query)」")
          .font(.subheadline)
          .foregroundStyle(Color.primary)
          .lineLimit(1)
        Spacer(minLength: 0)
        Image(systemName: "return")
          .font(.caption)
          .foregroundStyle(Color.secondary)
      }
      .frame(minHeight: Sizing.minTapTarget)
      .contentShape(Rectangle())
    }
    .buttonStyle(.plain)
  }

  private var suggestionsSection: some View {
    VStack(alignment: .leading, spacing: Spacing.s) {
      SearchSectionHeader(title: "搜索建议")
      VStack(spacing: 0) {
        ForEach(model.suggestions, id: \.self) { word in
          Button { model.submit(word) } label: {
            HStack(spacing: Spacing.m) {
              Image(systemName: "magnifyingglass")
                .font(.footnote)
                .foregroundStyle(Color.secondary)
              Text(verbatim: word)
                .font(.subheadline)
                .foregroundStyle(Color.primary)
                .lineLimit(1)
              Spacer(minLength: 0)
              Image(systemName: "arrow.up.left")
                .font(.caption)
                .foregroundStyle(Color.secondary)
            }
            .frame(minHeight: Sizing.minTapTarget)
            .contentShape(Rectangle())
          }
          .buttonStyle(.plain)
          if word != model.suggestions.last {
            Divider().padding(.leading, Spacing.xl)
          }
        }
      }
    }
  }

  // MARK: - 结果

  private var resultsContent: some View {
    ScrollView {
      LazyVStack(spacing: 0, pinnedViews: [.sectionHeaders]) {
        if !model.suggestions.isEmpty {
          suggestionsSection
            .padding(.horizontal, Spacing.l)
            .padding(.top, Spacing.s)
        }

        Section {
          resultBody
        } header: {
          resultHeader
        }
      }
    }
    // 换词 / 换域 / 改筛选时重建滚动视图，直接把位置复位到顶部。
    .id(resultIdentity)
    .scrollDismissesKeyboard(.interactively)
    .refreshable { await model.refresh() }
  }

  private var resultIdentity: String {
    "\(model.keyword)|\(model.scope.rawValue)|\(model.filters.order.rawValue)|"
      + "\(model.filters.duration.rawValue)"
  }

  private var resultHeader: some View {
    VStack(alignment: .leading, spacing: Spacing.s) {
      scopePicker
      if model.showsFilters {
        filterBar
      }
      if let total = model.total, total > 0 {
        Text(verbatim: "约 \(total) 条结果")
          .font(.footnote)
          .foregroundStyle(Color.secondary)
      }
    }
    .padding(.horizontal, Spacing.l)
    .padding(.vertical, Spacing.s)
    .frame(maxWidth: .infinity, alignment: .leading)
    .background(.bar)
    .overlay(alignment: .bottom) { Divider() }
  }

  private var scopePicker: some View {
    ScrollView(.horizontal) {
      HStack(spacing: Spacing.s) {
        ForEach(SearchScope.allCases) { scope in
          SearchChip(title: scope.title, isSelected: scope == model.scope) {
            model.setScope(scope)
          }
        }
      }
      .padding(.vertical, Spacing.xxs)
    }
    .scrollIndicators(.hidden)
  }

  private var filterBar: some View {
    HStack(spacing: Spacing.s) {
      Menu {
        ForEach(SearchOrder.allCases) { order in
          Button {
            model.setOrder(order)
          } label: {
            if order == model.filters.order {
              Label(order.title, systemImage: "checkmark")
            } else {
              Text(verbatim: order.title)
            }
          }
        }
      } label: {
        Label(model.filters.order.title, systemImage: "arrow.up.arrow.down")
          .font(.subheadline)
      }

      Menu {
        ForEach(SearchDuration.allCases) { duration in
          Button {
            model.setDuration(duration)
          } label: {
            if duration == model.filters.duration {
              Label(duration.title, systemImage: "checkmark")
            } else {
              Text(verbatim: duration.title)
            }
          }
        }
      } label: {
        Label(model.filters.duration.title, systemImage: "clock")
          .font(.subheadline)
      }

      Spacer(minLength: 0)

      if model.filters.isActive {
        Button("重置") { model.resetFilters() }
          .font(.subheadline)
          .foregroundStyle(Color.secondary)
      }
    }
    .buttonStyle(.glass)
  }

  @ViewBuilder private var resultBody: some View {
    if model.showsSkeleton {
      VStack(spacing: 0) {
        ForEach(0..<6, id: \.self) { _ in
          SearchRowSkeleton()
            .padding(.horizontal, Spacing.l)
          Divider().padding(.leading, Spacing.l)
        }
      }
    } else if model.isBlockingError, let failure = model.error {
      errorState(failure)
        .padding(.horizontal, Spacing.l)
        .padding(.top, Spacing.xxl)
    } else if model.isEmptyResult {
      ContentUnavailableView.search(text: model.keyword)
        .padding(.horizontal, Spacing.l)
        .padding(.top, Spacing.xxl)
    } else {
      rows
      // 本页条目全被过滤但还有下一页：自动续拉，避免用户看到假空态。
      if model.items.isEmpty, model.nextPage != nil, !model.isLoading {
        ProgressView()
          .padding(.vertical, Spacing.xl)
          .frame(maxWidth: .infinity)
          .onAppear { Task { await model.loadMore() } }
      }
      footer
    }
  }

  private var rows: some View {
    ForEach(model.items) { item in
      row(for: item)
        .padding(.horizontal, Spacing.l)
        .onAppear {
          guard item.id == model.items.last?.id else { return }
          Task { await model.loadMore() }
        }
      Divider().padding(.leading, Spacing.l)
    }
  }

  @ViewBuilder private func row(for item: SearchResultItem) -> some View {
    if let route = model.route(for: item) {
      NavigationLink(value: route) {
        rowLabel(item, accessory: "chevron.right")
      }
      .buttonStyle(.plain)
    } else if let url = model.webURL(for: item) {
      Link(destination: url) {
        rowLabel(item, accessory: "arrow.up.right")
      }
      .buttonStyle(.plain)
    } else {
      rowLabel(item, accessory: nil)
    }
  }

  private func rowLabel(_ item: SearchResultItem, accessory: String?) -> some View {
    HStack(spacing: Spacing.s) {
      rowContent(item)
      if let accessory {
        Image(systemName: accessory)
          .font(.caption.weight(.semibold))
          .foregroundStyle(Color.secondary)
          .accessibilityHidden(true)
      }
    }
  }

  @ViewBuilder private func rowContent(_ item: SearchResultItem) -> some View {
    switch item {
    case .video(_, let card):
      SearchVideoRow(card: card)
    case .person(let person):
      SearchPersonRow(person: person)
    case .link(let link):
      SearchLinkRow(link: link)
    }
  }

  @ViewBuilder private var footer: some View {
    if let failure = model.error, !model.items.isEmpty {
      VStack(spacing: Spacing.s) {
        Text(verbatim: failure.message)
          .font(.footnote)
          .foregroundStyle(Color.secondary)
          .multilineTextAlignment(.center)
        if let url = failure.continuationURL {
          Link("去网页验证", destination: url)
            .font(.footnote)
        }
        Button("重试") { model.retry() }
      }
      .padding(.vertical, Spacing.l)
      .frame(maxWidth: .infinity)
    } else if model.isLoadingMore {
      ProgressView()
        .padding(.vertical, Spacing.l)
        .frame(maxWidth: .infinity)
    } else if model.isFinished, !model.items.isEmpty {
      Text("没有更多了")
        .font(.footnote)
        .foregroundStyle(Color.secondary)
        .padding(.vertical, Spacing.l)
        .frame(maxWidth: .infinity)
    }
  }

  private func errorState(_ failure: SearchFailure) -> some View {
    let title = failure.isRiskControl ? "搜索需要验证" : "搜索失败"
    let icon = failure.isRiskControl ? "exclamationmark.shield" : "wifi.exclamationmark"
    return ContentUnavailableView {
      Label { Text(verbatim: title) } icon: { Image(systemName: icon) }
    } description: {
      Text(verbatim: failure.message)
    } actions: {
      if let url = failure.continuationURL {
        Link("去网页验证", destination: url)
      }
      Button("重试") { model.retry() }
    }
  }

  // MARK: - 绑定

  private var historyIssueBinding: Binding<Bool> {
    Binding(
      get: { model.historyIssue != nil },
      set: { if !$0 { model.clearHistoryIssue() } })
  }
}

// MARK: - 空态分区标题

/// 搜索空态的分区标题；右侧可带一个文字动作（如「清空」历史）。
private struct SearchSectionHeader: View {
  let title: String
  var actionTitle: String? = nil
  var action: (() -> Void)? = nil

  var body: some View {
    HStack(alignment: .firstTextBaseline, spacing: Spacing.s) {
      Text(verbatim: title)
        .font(.headline)
        .accessibilityAddTraits(.isHeader)
      Spacer(minLength: Spacing.s)
      if let actionTitle, let action {
        Button(actionTitle, action: action)
          .font(.subheadline)
          .foregroundStyle(Color.secondary)
          .frame(minWidth: Sizing.minTapTarget, minHeight: Sizing.minTapTarget)
          .contentShape(Rectangle())
      }
    }
  }
}

// MARK: - 展示文案

// 设计系统不带语言相关字符串，域 / 排序 / 时长的中文名留在 App 层。
// 本地化键在 String Catalog 里与这些字面量一致。
private extension SearchScope {
  var title: String {
    switch self {
    case .mixed: return "综合"
    case .video: return "视频"
    case .bangumi: return "番剧"
    case .cinema: return "影视"
    case .live: return "直播"
    case .creator: return "用户"
    case .article: return "专栏"
    }
  }
}

private extension SearchOrder {
  var title: String {
    switch self {
    case .totalrank: return "综合排序"
    case .click: return "最多播放"
    case .pubdate: return "最新发布"
    }
  }
}

private extension SearchDuration {
  var title: String {
    switch self {
    case .any: return "全部时长"
    case .brief: return "<10 分钟"
    case .medium: return "10–30 分钟"
    case .long: return "30–60 分钟"
    case .extended: return ">60 分钟"
    }
  }
}

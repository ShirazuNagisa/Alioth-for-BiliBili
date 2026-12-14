import AliothDesignSystem
import SwiftUI

/// `#Preview` 用的搜索服务：完全脱离内核，只喂展示模型。
@MainActor
final class PreviewSearchService: SearchService {
  enum Mode: Sendable {
    case results
    case empty
    case riskControl
    case failed
  }

  private let mode: Mode
  private var words: [String]

  init(
    mode: Mode = .results,
    history: [String] = ["示例搜索词", "SwiftUI", "番剧推荐", "直播回放", "一个特别长的搜索历史关键词"]
  ) {
    self.mode = mode
    self.words = history
  }

  func defaultWord() async -> String? { "示例默认搜索词" }

  func trends(limit: Int) async -> [SearchTrend] {
    let items = [
      SearchTrend(keyword: "示例热搜一", title: "示例热搜一"),
      SearchTrend(keyword: "示例热搜二", title: "示例热搜二"),
      SearchTrend(keyword: "示例热搜三", title: "示例热搜三"),
      SearchTrend(keyword: "示例热搜四", title: "示例热搜四"),
      SearchTrend(keyword: "示例热搜五", title: "示例热搜五"),
      SearchTrend(keyword: "示例热搜六", title: "示例热搜六"),
    ]
    return Array(items.prefix(limit))
  }

  func suggestions(_ term: String) async -> [String] {
    ["\(term) 教程", "\(term) 合集", "\(term) 直播回放"]
  }

  func search(
    term: String, scope: SearchScope, page: Int, filters: SearchFilters
  ) async throws -> SearchPage {
    switch mode {
    case .riskControl:
      throw SearchFailure(
        message: "搜索需要验证",
        continuationURL: URL(string: "https://search.bilibili.com/all?keyword=preview"))
    case .failed:
      throw SearchFailure(message: "网络连接失败，请稍后重试")
    case .empty:
      return SearchPage(items: [], nextPage: nil, total: 0)
    case .results:
      guard page == 1 else { return SearchPage(items: [], nextPage: nil, total: 24) }
      return SearchPage(items: Self.items, nextPage: 2, total: 24)
    }
  }

  func history() async -> [String] { words }

  func writeHistory(
    _ change: SearchHistoryChange, failure: @escaping @MainActor (String) -> Void
  ) {
    switch change {
    case .record(let term):
      words = Array(([term] + words.filter { $0 != term }).prefix(20))
    case .remove(let term):
      words.removeAll { $0 == term }
    case .clear:
      words = []
    }
  }

  /// 结果态示例：视频 + 用户 + 番剧 + 直播 + 专栏，覆盖三种行。
  private static var items: [SearchResultItem] {
    let videos = PreviewFixtures.videos.prefix(4).map {
      SearchResultItem.video(id: "v:\($0.bvid)", card: $0)
    }
    let person = SearchResultItem.person(
      SearchPersonModel(
        mid: 2,
        name: "示例 UP 主",
        avatarURL: PreviewFixtures.artworkURLs[1],
        meta: "Lv.6 · 12.3 万 粉丝 · 240 个视频",
        liveRoomID: 3))
    let season = SearchResultItem.link(
      SearchLinkModel(
        id: "s1", kind: .season(1), title: "示例番剧",
        coverURL: PreviewFixtures.artworkURLs[2],
        description: "番剧 · 更新至第 12 话 · 2026 年"))
    let live = SearchResultItem.link(
      SearchLinkModel(
        id: "r1", kind: .room(1), title: "示例直播间",
        coverURL: PreviewFixtures.artworkURLs[3],
        description: "示例主播 · 游戏 · 12.3 万 人气"))
    let article = SearchResultItem.link(
      SearchLinkModel(
        id: "a1", kind: .article(1), title: "示例专栏文章",
        coverURL: PreviewFixtures.artworkURLs[4],
        description: "专栏 · 示例摘要，长文本在这里换行显示。"))
    return videos + [person, season, live, article]
  }
}

/// 预览宿主：可选先提交一个搜索词，再交给 `SearchView`。
@MainActor
private struct SearchPreviewHarness: View {
  private let term: String?
  @State private var model: SearchViewModel

  init(mode: PreviewSearchService.Mode, term: String? = nil) {
    self.term = term
    _model = State(initialValue: SearchViewModel(service: PreviewSearchService(mode: mode)))
  }

  var body: some View {
    NavigationStack {
      SearchView(model: model)
        .navigationDestination(for: Route.self) { route in
          ContentUnavailableView {
            Label { Text(verbatim: "预览目的地") } icon: { Image(systemName: "hourglass") }
          } description: {
            Text(verbatim: String(describing: route))
          }
        }
    }
    .previewArtworkLoader()
    .task {
      if let term, !model.hasSearched { model.submit(term) }
    }
  }
}

#Preview("空态") {
  SearchPreviewHarness(mode: .results)
}

#Preview("结果态") {
  SearchPreviewHarness(mode: .results, term: "示例")
}

#Preview("空结果") {
  SearchPreviewHarness(mode: .empty, term: "不存在的关键词")
}

#Preview("风控") {
  SearchPreviewHarness(mode: .riskControl, term: "风控关键词")
}

#Preview("失败") {
  SearchPreviewHarness(mode: .failed, term: "断网关键词")
}

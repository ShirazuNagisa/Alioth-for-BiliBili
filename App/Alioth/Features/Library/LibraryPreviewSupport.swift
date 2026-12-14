import AliothDesignSystem
import Foundation

/// `#Preview` 用 mock：完全不碰内核，固定返回同一页。
@MainActor
final class PreviewLibraryService: LibraryService {
  private let page: LibraryPage

  init(_ page: LibraryPage) {
    self.page = page
  }

  func page(section: LibrarySection, cursor: String?) async throws -> LibraryPage { page }

  func folder(id: Int64, cursor: String?) async throws -> LibraryPage { page }
}

extension LibraryRowModel {
  /// 预览列表：覆盖视频、收藏夹、番剧、UP 主与不可用五种行样式。
  static let previewRows: [LibraryRowModel] = [
    LibraryRowModel(
      id: "preview-video",
      title: "示例视频：封面、作者与续播进度都在这一行里",
      subtitle: "示例 UP 主",
      coverURL: PreviewFixtures.artworkURLs[0],
      progress: 0.42,
      target: .video(bvid: "BV1preview001", cid: 101)
    ),
    LibraryRowModel(
      id: "preview-folder",
      title: "示例收藏夹",
      subtitle: "收藏夹 · 12 项",
      coverURL: PreviewFixtures.artworkURLs[1],
      target: .folder(id: 1)
    ),
    LibraryRowModel(
      id: "preview-season",
      title: "示例番剧",
      subtitle: "番剧 · 已看完",
      coverURL: PreviewFixtures.artworkURLs[2],
      target: .season(id: 2)
    ),
    LibraryRowModel(
      id: "preview-creator",
      title: "示例 UP 主",
      subtitle: "这个人很神秘，什么都没有写",
      coverURL: PreviewFixtures.artworkURLs[3],
      target: .creator(mid: 3)
    ),
    LibraryRowModel(
      id: "preview-unavailable",
      title: "已失效的收藏",
      subtitle: "示例 UP 主",
      badge: String(localized: "已失效"),
      target: .unavailable
    )
  ]
}

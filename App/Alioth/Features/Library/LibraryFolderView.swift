import AliothDesignSystem
import SwiftUI

/// 收藏夹内页：`BiliAPI.favoriteMedia` 的分页列表。
///
/// 路由只带收藏夹 id，拿不到标题；有标题时由调用方传入（例如预览），
/// 否则用「收藏夹」作为导航标题。
struct LibraryFolderView: View {
  private let folderID: Int64
  private let title: String
  @State private var model: LibraryViewModel

  init(folderID: Int64, title: String = "收藏夹") {
    self.folderID = folderID
    self.title = title
    _model = State(
      initialValue: LibraryViewModel(folderID: folderID, service: LibraryServiceAdapter()))
  }

  /// `#Preview` / 注入用：不碰内核。
  init(folderID: Int64, title: String = "收藏夹", service: any LibraryService) {
    self.folderID = folderID
    self.title = title
    _model = State(initialValue: LibraryViewModel(folderID: folderID, service: service))
  }

  var body: some View {
    LibraryListPage(
      title: title,
      emptyTitle: "收藏夹是空的",
      emptyDescription: "收藏视频后会显示在这里。",
      emptySystemImage: "star",
      model: model
    )
  }
}

#Preview("收藏夹") {
  NavigationStack {
    LibraryFolderView(
      folderID: 1,
      title: "示例收藏夹",
      service: PreviewLibraryService(
        LibraryPage(items: LibraryRowModel.previewRows, nextCursor: nil))
    )
  }
  .environment(
    \.accountModel,
    AccountModel.preview(.signedIn(AccountSummary(uid: "2", name: "示例账号")))
  )
  .previewArtworkLoader()
}

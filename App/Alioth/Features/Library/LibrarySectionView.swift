import AliothDesignSystem
import SwiftUI

/// 媒体库五个入口之一的列表页。
///
/// 数据源在 `init` 里选真实适配器；`#Preview` 走注入的 mock，不碰内核。
struct LibrarySectionView: View {
  private let section: LibrarySection
  @State private var model: LibraryViewModel

  init(section: LibrarySection) {
    self.section = section
    _model = State(
      initialValue: LibraryViewModel(section: section, service: LibraryServiceAdapter()))
  }

  /// `#Preview` / 注入用：不碰内核。
  init(section: LibrarySection, service: any LibraryService) {
    self.section = section
    _model = State(initialValue: LibraryViewModel(section: section, service: service))
  }

  var body: some View {
    LibraryListPage(
      title: section.libraryTitle,
      emptyTitle: section.emptyTitle,
      emptyDescription: section.emptyDescription,
      emptySystemImage: section.emptySystemImage,
      model: model
    )
  }
}

#Preview("观看记录") {
  NavigationStack {
    LibrarySectionView(
      section: .history,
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

#Preview("未登录") {
  NavigationStack {
    LibrarySectionView(
      section: .favorite,
      service: PreviewLibraryService(LibraryPage())
    )
  }
  .environment(\.accountModel, AccountModel.preview(.guest))
  .previewArtworkLoader()
}

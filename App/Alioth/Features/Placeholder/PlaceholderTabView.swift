import AliothDesignSystem
import SwiftUI

/// 根标签的占位页：大标题 + `ContentUnavailableView`。
///
/// 只说明「尚未完成」，不展示任何数据。首页等模块由后续阶段替换，
/// 页面调用与账号入口保持不变。
struct PlaceholderTabView: View {
  let title: LocalizedStringKey
  let systemImage: String

  var body: some View {
    ContentUnavailableView {
      Label(title, systemImage: systemImage)
    } description: {
      Text("该模块将在后续阶段完成")
    }
    .navigationTitle(title)
    .toolbarTitleDisplayMode(.inlineLarge)
    .accountToolbar()
  }
}

#Preview {
  NavigationStack {
    PlaceholderTabView(title: "首页", systemImage: "house")
  }
}

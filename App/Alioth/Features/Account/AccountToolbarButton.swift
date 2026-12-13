import AliothDesignSystem
import SwiftUI

extension View {
  /// 导航栏右上角的账号入口。
  ///
  /// 所有主页面统一挂这个修饰器：已登录显示头像，未登录显示占位图标，
  /// 点击打开账号面板。页面只调用 `accountToolbar()`，不需要跟着改。
  func accountToolbar() -> some View {
    modifier(AccountToolbarModifier())
  }
}

private struct AccountToolbarModifier: ViewModifier {
  @Environment(\.accountModel) private var account
  @State private var showsAccount = false

  func body(content: Content) -> some View {
    content
      .toolbar {
        ToolbarItem(placement: .topBarTrailing) {
          Button {
            showsAccount = true
          } label: {
            if let avatarURL = account?.status.profile?.avatarURL {
              AvatarView(url: avatarURL, size: .medium)
            } else {
              Image(systemName: "person.crop.circle")
            }
          }
          .accessibilityLabel("账号")
        }
      }
      .sheet(isPresented: $showsAccount) {
        AccountSheet()
      }
  }
}

#Preview("未登录") {
  NavigationStack {
    Color.clear
      .navigationTitle("首页")
      .accountToolbar()
  }
  .environment(\.accountModel, AccountModel.preview(.guest))
  .previewArtworkLoader()
}

#Preview("已登录") {
  NavigationStack {
    Color.clear
      .navigationTitle("首页")
      .accountToolbar()
  }
  .environment(
    \.accountModel,
    AccountModel.preview(
      .signedIn(
        AccountSummary(
          uid: "2",
          name: "示例账号",
          avatarURL: PreviewFixtures.artworkURLs.first
        )
      )
    )
  )
  .previewArtworkLoader()
}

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
  func body(content: Content) -> some View {
    content
      .toolbar {
        ToolbarItem(placement: .topBarTrailing) {
          AccountAvatarButton()
        }
        .sharedBackgroundVisibility(.hidden)
      }
  }
}

/// 账号头像入口：已登录显示头像，未登录显示占位图标，点击打开账号面板。
///
/// 根页面的大标题行和（兼容用）导航栏工具项共用它；可点区域 44pt，视觉头像 28pt。
struct AccountAvatarButton: View {
  @Environment(\.accountModel) private var account
  @State private var showsAccount = false

  var body: some View {
    Button {
      showsAccount = true
    } label: {
      Group {
        if let avatarURL = account?.status.profile?.avatarURL {
          AvatarView(url: avatarURL, size: .header)
        } else {
          Image(systemName: "person.crop.circle")
            .font(.title2)
            .foregroundStyle(Color.secondary)
        }
      }
      .frame(width: Sizing.minTapTarget, height: Sizing.minTapTarget)
      .contentShape(Rectangle())
    }
    .accessibilityLabel("账号")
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

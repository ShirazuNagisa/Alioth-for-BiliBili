import AliothDesignSystem
import SwiftUI

/// 动态页：未登录是登录引导，已登录是诚实的占位（不展示任何数据）。
struct DynamicsView: View {
  @Environment(\.accountModel) private var account
  @State private var showsLogin = false

  var body: some View {
    content
      .navigationTitle("动态")
      .toolbarTitleDisplayMode(.inlineLarge)
      .accountToolbar()
      .sheet(isPresented: $showsLogin) {
        NavigationStack { LoginView() }
      }
  }

  @ViewBuilder private var content: some View {
    if account?.status.isSignedIn == true {
      ContentUnavailableView {
        Label("动态", systemImage: "bolt.heart")
      } description: {
        Text("该模块将在后续阶段完成")
      }
    } else {
      ContentUnavailableView {
        Label("登录后查看动态", systemImage: "bolt.heart")
      } description: {
        Text("登录账号后可以查看动态。")
      } actions: {
        Button("登录") { showsLogin = true }
          .buttonStyle(.borderedProminent)
      }
    }
  }
}

#Preview("未登录") {
  NavigationStack { DynamicsView() }
    .environment(\.accountModel, AccountModel.preview(.guest))
    .previewArtworkLoader()
}

#Preview("已登录") {
  NavigationStack { DynamicsView() }
    .environment(
      \.accountModel,
      AccountModel.preview(.signedIn(AccountSummary(uid: "2", name: "示例账号")))
    )
    .previewArtworkLoader()
}

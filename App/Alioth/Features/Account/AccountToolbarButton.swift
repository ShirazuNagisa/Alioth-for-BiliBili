import SwiftUI

extension View {
  /// 导航栏右上角的账号入口。
  ///
  /// 所有主页面统一挂这个修饰器：账号与登录由后续阶段替换实现，
  /// 页面只调用 `accountToolbar()`，不需要跟着改。
  func accountToolbar() -> some View {
    modifier(AccountToolbarModifier())
  }
}

/// 阶段 1 占位实现：只有图标与无障碍标签，没有动作。
private struct AccountToolbarModifier: ViewModifier {
  func body(content: Content) -> some View {
    content.toolbar {
      ToolbarItem(placement: .topBarTrailing) {
        Button {
          // 占位：账号与登录在后续阶段接入。
        } label: {
          Image(systemName: "person.crop.circle")
        }
        .accessibilityLabel("账号")
      }
    }
  }
}

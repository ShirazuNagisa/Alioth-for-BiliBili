import AliothDesignSystem
import SwiftUI

/// 根容器：五个标签，每个标签一条独立的导航栈。
struct RootTabView: View {
  @State private var selection: RootTab = .home
  @State private var homePath: [Route] = []
  @State private var dynamicsPath: [Route] = []
  @State private var browsePath: [Route] = []
  @State private var libraryPath: [Route] = []
  @State private var searchPath: [Route] = []

  var body: some View {
    TabView(selection: $selection) {
      Tab("首页", systemImage: "house", value: RootTab.home) {
        TabStack(path: $homePath) {
          PlaceholderTabView(title: "首页", systemImage: "house")
        }
      }

      Tab("动态", systemImage: "bolt.heart", value: RootTab.dynamics) {
        TabStack(path: $dynamicsPath) {
          PlaceholderTabView(title: "动态", systemImage: "bolt.heart")
        }
      }

      Tab("分区", systemImage: "square.grid.2x2", value: RootTab.browse) {
        TabStack(path: $browsePath) {
          PlaceholderTabView(title: "分区", systemImage: "square.grid.2x2")
        }
      }

      Tab("媒体库", systemImage: "rectangle.stack", value: RootTab.library) {
        TabStack(path: $libraryPath) {
          PlaceholderTabView(title: "媒体库", systemImage: "rectangle.stack")
        }
      }

      // iOS 26 的独立搜索标签：`role:` 用非可选 `Value` 的重载（value: RootTab.search）。
      Tab("搜索", systemImage: "magnifyingglass", value: RootTab.search, role: .search) {
        TabStack(path: $searchPath) {
          PlaceholderTabView(title: "搜索", systemImage: "magnifyingglass")
        }
      }
    }
    .tabBarMinimizeBehavior(.onScrollDown)
  }
}

/// 单个标签的导航栈。`navigationDestination` 必须写在栈内容构建器内，
/// 挂在栈外会导致目的地不触发。
private struct TabStack<Content: View>: View {
  @Binding private var path: [Route]
  private let content: () -> Content

  init(path: Binding<[Route]>, @ViewBuilder content: @escaping () -> Content) {
    _path = path
    self.content = content
  }

  var body: some View {
    NavigationStack(path: $path) {
      content()
        .navigationDestination(for: Route.self) { route in
          RouteDestinationView(route: route)
        }
    }
  }
}

#Preview {
  RootTabView()
}

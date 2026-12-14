import AliothDesignSystem
import SwiftUI

/// 根容器：五个标签，每个标签一条独立的导航栈。
struct RootTabView: View {
  @Environment(\.playbackSession) private var playback
  @State private var selection: RootTab = .home
  @State private var homePath: [Route] = []
  @State private var dynamicsPath: [Route] = []
  @State private var browsePath: [Route] = []
  @State private var libraryPath: [Route] = []
  @State private var searchPath: [Route] = []

  var body: some View {
    ZStack {
      // 详情展开时底层页面仍在视觉上被盖住；无障碍树也必须一起隐藏，
      // 否则 VoiceOver 会滑进首页卡片 / Tab 栏 / mini player。
      tabContent
        .accessibilityHidden(playback?.isDetailExpanded == true)

      // 详情全屏层：首页卡片和 mini player 都从这里展开，收起按设置进 mini 或回卡片。
      if let playback, playback.isDetailExpanded, let request = playback.request {
        ExpandedVideoDetail(
          session: playback,
          request: request,
          originFrame: playback.detailOriginFrame,
          collapseFrame: playback.detailCollapseFrame
        )
        .zIndex(10)
      }
    }
    .environment(\.activeRootTab, selection)
  }

  private var tabContent: some View {
    TabView(selection: $selection) {
      Tab("首页", systemImage: "house", value: RootTab.home) {
        // 首页的 `navigationDestination` 由 `HomeView` 自己注册：
        // zoom 转场要求卡片的 `matchedTransitionSource` 与目的地的
        // `navigationTransition(.zoom(sourceID:in:))` 共用同一个 namespace，
        // 放在同一个作用域里最稳。其它标签仍用 `TabStack` 统一注册。
        NavigationStack(path: $homePath) {
          HomeView(path: $homePath)
        }
      }

      Tab("动态", systemImage: "bolt.heart", value: RootTab.dynamics) {
        TabStack(path: $dynamicsPath) {
          DynamicsView()
        }
      }

      Tab("分区", systemImage: "square.grid.2x2", value: RootTab.browse) {
        TabStack(path: $browsePath) {
          BrowseView()
        }
      }

      Tab("媒体库", systemImage: "rectangle.stack", value: RootTab.library) {
        TabStack(path: $libraryPath) {
          LibraryView()
        }
      }

      // iOS 26 的独立搜索标签：`role:` 用非可选 `Value` 的重载（value: RootTab.search）。
      Tab("搜索", systemImage: "magnifyingglass", value: RootTab.search, role: .search) {
        TabStack(path: $searchPath) {
          SearchView()
        }
      }
    }
    .tabBarMinimizeBehavior(.onScrollDown)
    // iOS 26：标签栏上方的底部附件槽，Apple Music 式 mini player 的官方位置。
    // 26.1+ 用 `isEnabled:` 在详情页/全屏时真正隐藏附件槽；26.0 只能用条件内容，
    // 会出现一条空的玻璃胶囊（系统限制）。
    .modifier(PlaybackBottomAccessory(session: playback, onOpen: { $0.expandDetailFromMini() }))
  }
}

/// mini player 的底部附件槽封装。
///
/// iOS 26.1 的 `tabViewBottomAccessory(isEnabled:)` 可以在不需要时把整条附件槽隐藏；
/// 26.0 只有条件内容版本，会残留一条空玻璃胶囊，属于系统限制。
private struct PlaybackBottomAccessory: ViewModifier {
  let session: PlaybackSession?
  let onOpen: (PlaybackSession) -> Void

  @ViewBuilder func body(content: Content) -> some View {
    if #available(iOS 26.1, *) {
      content.tabViewBottomAccessory(isEnabled: session?.isMiniPlayerMounted == true) {
        if let session, session.isMiniPlayerMounted {
          MiniPlayerView(
            session: session,
            onOpen: { onOpen(session) },
            isHidden: session.isDetailExpanded
          )
        }
      }
    } else {
      content.tabViewBottomAccessory {
        if let session, session.isMiniPlayerMounted {
          MiniPlayerView(
            session: session,
            onOpen: { onOpen(session) },
            isHidden: session.isDetailExpanded
          )
        }
      }
    }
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
    .environment(\.accountModel, AccountModel.preview(.guest))
    .previewArtworkLoader()
}

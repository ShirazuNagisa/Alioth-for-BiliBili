import AliothDesignSystem
import SwiftUI
import UIKit

/// 视频详情页的全屏展开层。
///
/// 首页卡片和 mini player 都从这里展开：播放器从 `originFrame`（卡片封面 / mini 画面）
/// 长到详情页顶部；收起时播放器缩向 `collapseFrame`：
/// - 开启迷你播放器：缩向 mini player 的画面位置，播放继续；
/// - 关闭迷你播放器：缩回进入位置，随后停止播放。
///
/// 详情内容（标题/操作/简介/评论）随进度淡入。
struct ExpandedVideoDetail: View {
  let session: PlaybackSession
  let request: PlaybackRequest
  let originFrame: CGRect
  let collapseFrame: CGRect

  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @State private var progress: CGFloat = 0
  @State private var isCollapsing = false

  var body: some View {
    GeometryReader { proxy in
      // 详情页播放器最终位置：导航栏下方、通栏 16:9。
      let endFrame = CGRect(
        x: 0,
        y: proxy.safeAreaInsets.top + 44,
        width: proxy.size.width,
        height: proxy.size.width / Sizing.coverAspectRatio
      )

      ZStack {
        Color(uiColor: .systemBackground)
          .ignoresSafeArea()
          .opacity(Double(min(1, progress * 1.4)))

        NavigationStack {
          VideoDetailView(bvid: request.bvid, cid: request.cid)
            .background {
              // NavigationStack 自带不透明的系统背景，不会跟着 `progress` 淡出；
              // 收起时会把下面这层背景挡成白屏（见 `NavigationBackgroundClearer`）。
              NavigationBackgroundClearer()
                .frame(width: 0, height: 0)
            }
            .environment(
              \.playerExpansion,
              PlayerExpansionState(
                progress: progress,
                startFrame: isCollapsing ? collapseFrame : originFrame,
                endFrame: endFrame
              )
            )
            .toolbar {
              ToolbarItem(placement: .topBarLeading) {
                Button(action: collapse) {
                  Image(systemName: "chevron.down")
                    .font(.body.weight(.semibold))
                    .frame(minWidth: Sizing.minTapTarget, minHeight: Sizing.minTapTarget)
                    .contentShape(Rectangle())
                }
                .accessibilityLabel(Text("收起播放页"))
              }
            }
            .navigationDestination(for: Route.self) { route in
              RouteDestinationView(route: route)
            }
        }
      }
    }
    .accessibilityAddTraits(.isModal)
    .accessibilityAction(.escape) { collapse() }
    .onAppear {
      withAnimation(reduceMotion ? nil : Motion.emphasized) {
        progress = 1
      }
    }
    // 左滑退出：只在屏幕左边缘起手、以水平位移为主的拖动才触发。
    .simultaneousGesture(
      DragGesture(minimumDistance: 20).onEnded { value in
        guard value.startLocation.x < 40,
          value.translation.width > 80,
          abs(value.translation.height) < 80
        else { return }
        collapse()
      }
    )
  }

  private func collapse() {
    guard !isCollapsing else { return }
    isCollapsing = true
    withAnimation(reduceMotion ? nil : Motion.emphasized) {
      progress = 0
    } completion: {
      session.collapseDetail()
    }
  }
}

/// 把 NavigationStack 这条祖先链的视图背景改成透明。
///
/// 详情页收起时，`ExpandedVideoDetail` 的底色按 `progress` 淡出、露出首页；
/// 但 NavigationStack 内部的宿主视图自带不透明背景，会留 0.5 秒左右的白屏。
/// 只清理到最近的 `UINavigationController` 为止，不碰 App 根视图。
private struct NavigationBackgroundClearer: UIViewControllerRepresentable {
  func makeUIViewController(context: Context) -> UIViewController {
    Controller()
  }

  func updateUIViewController(_ controller: UIViewController, context: Context) {}

  private final class Controller: UIViewController {
    override func viewDidAppear(_ animated: Bool) {
      super.viewDidAppear(animated)
      clearBackgrounds()
    }

    override func viewDidLayoutSubviews() {
      super.viewDidLayoutSubviews()
      clearBackgrounds()
    }

    private func clearBackgrounds() {
      var current = view.superview
      var depth = 0
      while let candidate = current, depth < 16 {
        if candidate.backgroundColor != .clear {
          candidate.backgroundColor = .clear
        }
        if let navigation = candidate.next as? UINavigationController {
          navigation.view.backgroundColor = .clear
          return
        }
        current = candidate.superview
        depth += 1
      }
    }
  }
}

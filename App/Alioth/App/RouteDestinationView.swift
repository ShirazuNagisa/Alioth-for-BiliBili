import AliothDesignSystem
import SwiftUI

/// 路由目的地。必须挂在 `NavigationStack` 的内容构建器内。
struct RouteDestinationView: View {
  let route: Route

  var body: some View {
    switch route {
    case .video(let bvid, let cid):
      VideoDetailPlaceholderView(bvid: bvid, cid: cid)
    case .creator(let mid):
      CreatorPlaceholderView(mid: mid)
    }
  }
}

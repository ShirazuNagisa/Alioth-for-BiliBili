import SwiftUI

/// `Route.video` 的占位详情页。阶段 2 换成完整详情页。
struct VideoDetailPlaceholderView: View {
  let bvid: String
  let cid: Int64?

  var body: some View {
    ContentUnavailableView {
      Label("视频详情", systemImage: "play.rectangle")
    } description: {
      Text("视频详情页将在后续阶段完成")
      Text(verbatim: bvid)
        .monospaced()
    }
    .navigationTitle("视频详情")
  }
}

#Preview {
  NavigationStack {
    VideoDetailPlaceholderView(bvid: "BV1xx411c7mD", cid: nil)
  }
}

import SwiftUI

/// `Route.creator` 的占位页。
struct CreatorPlaceholderView: View {
  let mid: Int64

  var body: some View {
    ContentUnavailableView {
      Label("UP 主空间", systemImage: "person.crop.square")
    } description: {
      Text("该页面将在后续阶段完成")
      Text(verbatim: "mid \(mid)")
        .monospaced()
    }
    .navigationTitle("UP 主空间")
  }
}

#Preview {
  NavigationStack {
    CreatorPlaceholderView(mid: 2)
  }
}

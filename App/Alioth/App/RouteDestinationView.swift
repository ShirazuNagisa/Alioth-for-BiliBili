import AliothDesignSystem
import SwiftUI

/// 路由目的地。必须挂在 `NavigationStack` 的内容构建器内。
struct RouteDestinationView: View {
  let route: Route

  var body: some View {
    switch route {
    case .video(let bvid, let cid):
      VideoDetailView(bvid: bvid, cid: cid)
    case .creator(let mid):
      CreatorPlaceholderView(mid: mid)
    case .library(let section):
      LibrarySectionView(section: section)
    case .folder(let id):
      LibraryFolderView(folderID: id)
    case .season(let id):
      SeasonDetailView(id: id)
    case .live(let roomID):
      LiveRoomView(roomID: roomID)
    case .partition(let rid, let title):
      PartitionFeedView(rid: rid, title: title)
    case .bangumi(let category):
      BangumiView(category: category)
    }
  }
}

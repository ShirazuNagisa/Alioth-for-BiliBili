import AliothDesignSystem
import SwiftUI

/// 媒体库根页：未登录是登录引导，已登录显示五个入口。
///
/// 入口只是路由，不预取任何数据；每页的数据、分页与刷新由
/// `LibrarySectionView` / `LibraryFolderView` 自己负责。
struct LibraryView: View {
  @Environment(\.accountModel) private var account
  @State private var showsLogin = false

  var body: some View {
    content
      .navigationTitle("媒体库")
      .toolbarTitleDisplayMode(.inlineLarge)
      .accountToolbar()
      .sheet(isPresented: $showsLogin) {
        NavigationStack { LoginView() }
      }
  }

  @ViewBuilder private var content: some View {
    if account?.status.isSignedIn == true {
      List {
        Section {
          ForEach(LibrarySection.allCases) { section in
            NavigationLink(value: Route.library(section: section)) {
              LibraryEntryRow(section: section)
            }
          }
        } footer: {
          Text("媒体库内容来自当前登录账号。")
        }
      }
      .listStyle(.insetGrouped)
    } else {
      ContentUnavailableView {
        Label("登录后查看媒体库", systemImage: "rectangle.stack")
      } description: {
        Text("登录账号后可以查看媒体库。")
      } actions: {
        Button("登录") { showsLogin = true }
          .buttonStyle(.borderedProminent)
      }
    }
  }
}

/// 根页的入口行：彩色图标 + 标题 + 一句说明。
private struct LibraryEntryRow: View {
  let section: LibrarySection

  var body: some View {
    HStack(spacing: Spacing.m) {
      Image(systemName: section.librarySystemImage)
        .font(.system(size: 15, weight: .semibold))
        .foregroundStyle(Color.accentColor)
        .frame(width: 30, height: 30)
        .background(
          Color.accentColor.opacity(0.12),
          in: RoundedRectangle(cornerRadius: 8, style: .continuous)
        )
        .accessibilityHidden(true)
      VStack(alignment: .leading, spacing: Spacing.xxs) {
        Text(section.libraryTitle)
          .font(.body)
        Text(section.librarySubtitle)
          .font(.footnote)
          .foregroundStyle(Color.secondary)
      }
    }
    .padding(.vertical, Spacing.xs)
    .accessibilityElement(children: .combine)
  }
}

// MARK: - 入口文案

extension LibrarySection {
  /// 入口标题（根页行、子页导航标题共用）。
  var libraryTitle: String {
    switch self {
    case .favorite: String(localized: "我的收藏")
    case .history: String(localized: "观看记录")
    case .later: String(localized: "稍后再看")
    case .subscribed: String(localized: "我的订阅")
    case .following: String(localized: "关注")
    }
  }

  var librarySubtitle: String {
    switch self {
    case .favorite: String(localized: "自己创建的收藏夹与合集")
    case .history: String(localized: "最近观看的视频")
    case .later: String(localized: "还没来得及看的视频")
    case .subscribed: String(localized: "收藏的他人收藏夹与合集")
    case .following: String(localized: "关注的 UP 主")
    }
  }

  var librarySystemImage: String {
    switch self {
    case .favorite: "star"
    case .history: "clock.arrow.circlepath"
    case .later: "clock"
    case .subscribed: "rectangle.stack"
    case .following: "person.2"
    }
  }

  var emptyTitle: String {
    switch self {
    case .favorite: String(localized: "还没有收藏夹")
    case .history: String(localized: "还没有观看记录")
    case .later: String(localized: "稍后再看是空的")
    case .subscribed: String(localized: "还没有订阅")
    case .following: String(localized: "还没有关注任何 UP 主")
    }
  }

  var emptyDescription: String {
    switch self {
    case .favorite: String(localized: "创建或收藏视频后会显示在这里。")
    case .history: String(localized: "看过的视频会显示在这里。")
    case .later: String(localized: "把想看的视频加入稍后再看后会显示在这里。")
    case .subscribed: String(localized: "订阅他人的收藏夹或合集后会显示在这里。")
    case .following: String(localized: "在视频页关注 UP 主后会显示在这里。")
    }
  }

  var emptySystemImage: String {
    switch self {
    case .favorite: "star"
    case .history: "clock.arrow.circlepath"
    case .later: "clock"
    case .subscribed: "rectangle.stack"
    case .following: "person.2"
    }
  }
}

// MARK: - 预览

#Preview("未登录") {
  NavigationStack { LibraryView() }
    .environment(\.accountModel, AccountModel.preview(.guest))
    .previewArtworkLoader()
}

#Preview("已登录") {
  NavigationStack { LibraryView() }
    .environment(
      \.accountModel,
      AccountModel.preview(.signedIn(AccountSummary(uid: "2", name: "示例账号")))
    )
    .previewArtworkLoader()
}

import SwiftUI

@main
struct AliothApp: App {
  @StateObject private var accounts = AccountContext()
  @AppStorage(HighRefreshRate.key) private var force120 = false
  @Environment(\.scenePhase) private var scenePhase

  var body: some Scene {
    WindowGroup {
      RootView()
        .environmentObject(accounts)
        .task { await accounts.refresh() }
        .onChange(of: scenePhase, initial: true) { _, phase in
          HighRefreshRate.shared.set(force120 && phase == .active)
        }
        .onOpenURL { url in
          if OfficialAppHandoff.shared.returnedToSender(url) { return }
        }
    }
  }
}

/// Shell. On iOS 26 the system tab bar renders with Liquid Glass automatically.
struct RootView: View {
  @State private var selection: RootTab = .discover
  @AppStorage("appearance") private var appearance = "system"

  enum RootTab: Hashable {
    case discover, dynamics, live, mine
  }

  var body: some View {
    TabView(selection: $selection) {
      Tab("发现", systemImage: "safari", value: RootTab.discover) {
        DiscoverView()
      }
      Tab("动态", systemImage: "bolt.heart", value: RootTab.dynamics) {
        NavigationStack { DynamicsView() }
      }
      Tab("直播", systemImage: "play.tv", value: RootTab.live) {
        NavigationStack { LiveHomeView() }
      }
      Tab("我的", systemImage: "person.crop.circle", value: RootTab.mine) {
        NavigationStack { MineView() }
      }
    }
    .preferredColorScheme(appearance == "dark" ? .dark : appearance == "light" ? .light : nil)
    #if DEBUG
      .onAppear {
        if UserDefaults.standard.bool(forKey: "alioth.openLive") { selection = .live }
        if UserDefaults.standard.bool(forKey: "alioth.openDynamics") { selection = .dynamics }
      }
    #endif
  }
}

struct PlaceholderPage: View {
  let title: String

  var body: some View {
    List {
      Section("状态") {
        Label("界面建设中", systemImage: "hammer")
      }
    }
    .navigationTitle(title)
  }
}

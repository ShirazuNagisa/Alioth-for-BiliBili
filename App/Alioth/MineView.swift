import SwiftUI

struct MineView: View {
  @EnvironmentObject private var accounts: AccountContext
  @State private var showingQRLogin = false

  var body: some View {
    List {
      Section("账号") {
        if let active = accounts.state.accounts.first(where: { $0.id == accounts.state.active }) {
          Label(active.label.isEmpty ? "已登录账号" : active.label, systemImage: "person.crop.circle.fill")
          Text("UID \(active.id)").font(.footnote).foregroundStyle(.secondary)
        } else {
          Label("未登录（游客模式）", systemImage: "person.crop.circle.badge.questionmark")
          Button("扫码登录", systemImage: "qrcode") { showingQRLogin = true }
            .buttonStyle(.glass)
        }
      }
      Section("消息") {
        NavigationLink { InboxView() } label: {
          Label("私信", systemImage: "message")
        }
      }
      Section("资料库") {
        ForEach(MineSection.allCases) { section in
          NavigationLink { LibraryView(section: section) } label: {
            Label(section.label, systemImage: section == .favorite ? "star" : section == .history ? "clock" : section == .later ? "bookmark" : "person.2")
          }
        }
      }
      if !accounts.state.accounts.isEmpty {
        Section("已保存账号") {
          ForEach(accounts.state.accounts) { account in
            HStack {
              Text(account.label.isEmpty ? account.id : account.label)
              Spacer()
              if account.id == accounts.state.active {
                Image(systemName: "checkmark").foregroundStyle(.secondary)
              }
            }
          }
        }
      }
    }
    .navigationTitle("我的")
    .toolbar {
      ToolbarItem(placement: .topBarTrailing) {
        NavigationLink { SettingsView() } label: {
          Label("设置", systemImage: "gearshape")
        }
      }
    }
    .sheet(isPresented: $showingQRLogin) {
      LoginView()
        .environmentObject(accounts)
    }
  }
}

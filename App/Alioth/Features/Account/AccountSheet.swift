import AliothDesignSystem
import SwiftUI

/// 账号面板：未登录是登录引导，已登录是账号信息与退出登录。
///
/// 「设置」「关于」在本阶段只有占位行，内容由后续阶段实现。
struct AccountSheet: View {
  @Environment(\.accountModel) private var account
  @Environment(\.dismiss) private var dismiss

  @State private var showsLogin = false
  @State private var confirmsSignOut = false

  var body: some View {
    NavigationStack {
      List {
        if let summary = account?.status.profile {
          signedInSections(summary)
        } else {
          guestSection
        }
        placeholderSection
      }
      .navigationTitle("账号")
      .toolbar {
        ToolbarItem(placement: .topBarTrailing) {
          Button("关闭") { dismiss() }
        }
      }
      .navigationDestination(isPresented: $showsLogin) {
        LoginView()
      }
      .alert("退出登录", isPresented: $confirmsSignOut) {
        Button("取消", role: .cancel) {}
        Button("退出登录", role: .destructive) {
          Task { await account?.signOut() }
        }
      } message: {
        Text("退出后需要重新登录。")
      }
    }
    .alert("无法完成操作", isPresented: issueBinding) {
      Button("好", role: .cancel) { account?.issue = nil }
    } message: {
      Text(account?.issue ?? "")
    }
  }

  private var issueBinding: Binding<Bool> {
    Binding(
      get: { account?.issue != nil },
      set: { if !$0 { account?.issue = nil } }
    )
  }

  private var guestSection: some View {
    Section {
      VStack(spacing: Spacing.m) {
        Image(systemName: "person.crop.circle")
          .font(.largeTitle)
          .foregroundStyle(.secondary)
        Text("未登录")
          .font(.headline)
        Text("登录后可以查看动态与媒体库。")
          .font(.subheadline)
          .foregroundStyle(.secondary)
          .multilineTextAlignment(.center)
        Button("登录") { showsLogin = true }
          .buttonStyle(.borderedProminent)
          .controlSize(.large)
          .disabled(account == nil)
      }
      .frame(maxWidth: .infinity)
      .padding(.vertical, Spacing.l)
      .listRowBackground(Color.clear)
    }
  }

  private func signedInSections(_ summary: AccountSummary) -> some View {
    Group {
      Section {
        HStack(spacing: Spacing.l) {
          AvatarView(url: summary.avatarURL, size: .large, accessibilityLabel: String(localized: "头像"))
          VStack(alignment: .leading, spacing: Spacing.xs) {
            Text(summary.name)
              .font(.headline)
            Text("UID \(summary.uid)")
              .font(.subheadline)
              .foregroundStyle(.secondary)
          }
        }
        .padding(.vertical, Spacing.xs)
      }

      Section {
        Button("退出登录", role: .destructive) { confirmsSignOut = true }
      }
    }
  }

  private var placeholderSection: some View {
    Section {
      LabeledContent("设置") {
        Text("即将推出").foregroundStyle(.secondary)
      }
      LabeledContent("关于") {
        Text("即将推出").foregroundStyle(.secondary)
      }
    }
  }
}

#Preview("未登录") {
  AccountSheet()
    .environment(\.accountModel, AccountModel.preview(.guest))
    .previewArtworkLoader()
}

#Preview("已登录") {
  AccountSheet()
    .environment(
      \.accountModel,
      AccountModel.preview(
        .signedIn(
          AccountSummary(
            uid: "2",
            name: "示例账号",
            avatarURL: PreviewFixtures.artworkURLs.first
          )
        )
      )
    )
    .previewArtworkLoader()
}

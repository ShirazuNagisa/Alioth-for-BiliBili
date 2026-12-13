import AliothDesignSystem
import SwiftUI

/// 收藏夹选择 sheet：列出全部收藏夹，`containsVideo` 预选，
/// 「完成」时按原状态算增删集合提交一次。
struct FavoriteFolderSheet: View {
  let model: VideoDetailViewModel

  @Environment(\.dismiss) private var dismiss
  @State private var selected: Set<Int64> = []
  @State private var original: Set<Int64> = []
  @State private var hasPrepared = false
  @State private var isSaving = false

  var body: some View {
    NavigationStack {
      content
        .navigationTitle("收藏夹")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
          ToolbarItem(placement: .cancellationAction) {
            Button("取消") { dismiss() }
          }
          ToolbarItem(placement: .confirmationAction) {
            Button("完成") {
              Task { await save() }
            }
            .disabled(!hasPrepared || isSaving)
          }
        }
        .task { await prepare() }
        .interactiveDismissDisabled(isSaving)
        .alert("无法完成操作", isPresented: actionError) {
          Button("好", role: .cancel) { model.clearActionError() }
        } message: {
          Text(verbatim: model.actionError ?? "")
        }
    }
  }

  // MARK: - 内容

  @ViewBuilder private var content: some View {
    if !hasPrepared {
      ProgressView()
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    } else if model.folders.isEmpty {
      ContentUnavailableView {
        Label("没有可用的收藏夹", systemImage: "folder")
      } description: {
        Text("请先在哔哩哔哩客户端创建收藏夹")
      } actions: {
        Button("重试") {
          Task { await prepare(force: true) }
        }
      }
    } else {
      List(model.folders) { folder in
        row(folder)
      }
      .listStyle(.insetGrouped)
    }
  }

  private func row(_ folder: FavoriteFolderModel) -> some View {
    let isSelected = selected.contains(folder.id)
    return Button {
      toggle(folder)
    } label: {
      HStack(spacing: Spacing.m) {
        VStack(alignment: .leading, spacing: Spacing.xxs) {
          HStack(spacing: Spacing.s) {
            Text(verbatim: folder.title)
              .font(.body)
              .foregroundStyle(Color.primary)
              .lineLimit(2)
            if folder.isDefault {
              Badge(String(localized: "默认"))
            }
          }
          if let count = CountFormatter.string(from: folder.mediaCount) {
            Text("\(count) 个内容")
              .font(.caption)
              .foregroundStyle(Color.secondary)
          }
        }

        Spacer(minLength: Spacing.s)

        Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
          .font(.title3)
          .foregroundStyle(isSelected ? Color.accentColor : Color.secondary)
      }
      .frame(minHeight: Sizing.minTapTarget)
      .contentShape(Rectangle())
    }
    .buttonStyle(.plain)
    .accessibilityValue(Text(isSelected ? String(localized: "已选中") : String(localized: "未选中")))
  }

  // MARK: - 状态

  private var actionError: Binding<Bool> {
    Binding(
      get: { model.actionError != nil },
      set: { if !$0 { model.clearActionError() } }
    )
  }

  private func prepare(force: Bool = false) async {
    if !force, hasPrepared { return }
    await model.loadFolders()
    original = Set(model.folders.filter(\.containsVideo).map(\.id))
    selected = original
    hasPrepared = true
  }

  private func toggle(_ folder: FavoriteFolderModel) {
    if selected.contains(folder.id) {
      selected.remove(folder.id)
    } else {
      selected.insert(folder.id)
    }
  }

  private func save() async {
    guard !isSaving else { return }
    isSaving = true
    defer { isSaving = false }

    let add = selected.subtracting(original)
    let remove = original.subtracting(selected)
    if await model.applyFavorite(add: Array(add), remove: Array(remove)) {
      dismiss()
    }
  }
}

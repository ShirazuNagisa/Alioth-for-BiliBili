import AliothDesignSystem
import SwiftUI

/// 分区网格区块。
///
/// 分区定义是内核静态表（`VideoSearchOptions.zones`），不发请求；
/// 点击后由调用方给出目的地（`.partition(rid:title:)`）。
struct PartitionView: View {
  let partitions: [PartitionModel]
  let route: (PartitionModel) -> Route

  @Environment(\.dynamicTypeSize) private var dynamicTypeSize

  private var columns: [GridItem] {
    let minimum = dynamicTypeSize.isAccessibilitySize ? 320.0 : 108
    return [GridItem(.adaptive(minimum: minimum), spacing: Spacing.s)]
  }

  var body: some View {
    LazyVGrid(columns: columns, spacing: Spacing.s) {
      ForEach(partitions) { partition in
        NavigationLink(value: route(partition)) {
          tile(partition)
        }
        .buttonStyle(.plain)
      }
    }
  }

  private func tile(_ partition: PartitionModel) -> some View {
    HStack(spacing: Spacing.s) {
      Image(systemName: partition.systemImage)
        .font(.footnote)
        .foregroundStyle(Color.accentColor)
        .frame(width: 18)
      Text(verbatim: partition.title)
        .font(.subheadline)
        .foregroundStyle(Color.primary)
        .lineLimit(2)
        .minimumScaleFactor(1)
      Spacer(minLength: 0)
    }
    .padding(.horizontal, Spacing.m)
    .frame(minHeight: Sizing.minTapTarget)
    .background(
      Color.secondary.opacity(0.08),
      in: .rect(cornerRadius: CornerRadius.control, style: .continuous)
    )
    .contentShape(Rectangle())
    .accessibilityElement(children: .combine)
    .accessibilityLabel(Text(verbatim: partition.title))
    .accessibilityAddTraits(.isButton)
  }
}

// MARK: - 预览

#Preview("分区网格") {
  NavigationStack {
    ScrollView {
      PartitionView(
        partitions: [
          PartitionModel(id: 0, title: "全部分区", systemImage: "square.grid.2x2"),
          PartitionModel(id: 1, title: "动画", systemImage: "sparkles.tv"),
          PartitionModel(id: 13, title: "番剧", systemImage: "tv"),
          PartitionModel(id: 167, title: "国创", systemImage: "paintpalette"),
          PartitionModel(id: 3, title: "音乐", systemImage: "music.note"),
          PartitionModel(id: 4, title: "游戏", systemImage: "gamecontroller"),
          PartitionModel(id: 36, title: "知识", systemImage: "book"),
          PartitionModel(id: 181, title: "影视", systemImage: "film"),
        ],
        route: { .partition(rid: $0.id, title: $0.title) }
      )
      .padding(Spacing.l)
    }
    .navigationTitle("分区")
    .navigationDestination(for: Route.self) { route in
      Text(verbatim: "\(route)")
    }
  }
}

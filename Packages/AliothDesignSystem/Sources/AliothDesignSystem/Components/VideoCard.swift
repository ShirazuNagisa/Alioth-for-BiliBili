import SwiftUI

/// 卡片封面的圆角形状。
///
/// 用 `ConcentricRectangle`：外层有圆角容器时自动同心收缩，
/// 没有容器时兜底到 `CornerRadius.card`。
enum CoverShape {
  static let rounded = ConcentricRectangle(corners: .concentric(minimum: .fixed(CornerRadius.card)))
}

/// `VideoCard` 封面作为 zoom 转场 source 所需的 id + namespace。
///
/// 用法（调用方）：
/// ```swift
/// @Namespace private var namespace
/// // 列表
/// VideoCard(model: model, onTap: { path.append(.video(bvid: model.bvid, cid: model.cid)) },
///           transitionSource: .init(id: model.id, in: namespace))
/// // 详情页
/// DetailView()
///   .navigationTransition(.zoom(sourceID: model.id, in: namespace))
/// ```
/// source 挂在**封面**上而不是整张卡片上，展开动画从封面位置长出来。
public struct VideoCardTransitionSource {
  public let id: String
  public let namespace: Namespace.ID

  public init(id: String, in namespace: Namespace.ID) {
    self.id = id
    self.namespace = namespace
  }
}

/// 视频卡片：16:9 封面 + 时长角标 + 标题 + 「UP 主 · 播放量」副行。
///
/// 组件内不含任何写死文案；标题、作者、菜单标题都来自 `VideoCardModel` /
/// `VideoCardMenuAction`，本地化在 App 的 String Catalog。
public struct VideoCard: View {
  private let model: VideoCardModel
  private let showsAvatar: Bool
  private let menuActions: [VideoCardMenuAction]
  private let onTap: (() -> Void)?
  private let transitionSource: VideoCardTransitionSource?

  /// - Parameters:
  ///   - showsAvatar: 是否显示 UP 主头像。
  ///   - menuActions: 非空时启用长按 contextMenu。
  ///   - onTap: nil 表示这张卡片不可点。
  ///   - transitionSource: 传了就给封面挂 `matchedTransitionSource`。
  public init(
    model: VideoCardModel,
    showsAvatar: Bool = true,
    menuActions: [VideoCardMenuAction] = [],
    onTap: (() -> Void)? = nil,
    transitionSource: VideoCardTransitionSource? = nil
  ) {
    self.model = model
    self.showsAvatar = showsAvatar
    self.menuActions = menuActions
    self.onTap = onTap
    self.transitionSource = transitionSource
  }

  public var body: some View {
    contextual
      .accessibilityElement(children: .combine)
      .accessibilityLabel(Text(verbatim: accessibilityText))
      .accessibilityAddTraits(onTap == nil ? [] : .isButton)
  }

  // MARK: - 组合

  @ViewBuilder private var contextual: some View {
    if menuActions.isEmpty {
      interactive
    } else {
      interactive.contextMenu { menuContent }
    }
  }

  @ViewBuilder private var interactive: some View {
    if let onTap {
      Button(action: onTap) { card }
        .buttonStyle(.plain)
    } else {
      card
    }
  }

  private var card: some View {
    VStack(alignment: .leading, spacing: Spacing.s) {
      transitionedCover
      footer
    }
    .contentShape(Rectangle())
  }

  // MARK: - 封面

  @ViewBuilder private var transitionedCover: some View {
    if let transitionSource {
      cover.matchedTransitionSource(id: transitionSource.id, in: transitionSource.namespace) {
        // matchedTransitionSource 只接受 RoundedRectangle 裁剪形状。
        $0.clipShape(.rect(cornerRadius: CornerRadius.card, style: .continuous))
      }
    } else {
      cover
    }
  }

  private var cover: some View {
    ArtworkImage(url: model.coverURL)
      .aspectRatio(Sizing.coverAspectRatio, contentMode: .fit)
      .clipShape(CoverShape.rounded)
      .overlay(alignment: .bottomTrailing) {
        if let duration = DurationFormatter.string(from: model.duration) {
          Text(verbatim: duration)
            .font(.caption)
            .monospacedDigit()
            .foregroundStyle(Color.white)
            .padding(.horizontal, Spacing.s)
            .padding(.vertical, Spacing.xs)
            .background(Color.black.opacity(0.55), in: Capsule())
            .padding(Spacing.s)
            .accessibilityHidden(true)
        }
      }
  }

  // MARK: - 文字行

  private var footer: some View {
    HStack(alignment: .top, spacing: Spacing.s) {
      if showsAvatar {
        AvatarView(url: model.authorAvatarURL, size: .medium)
      }
      VStack(alignment: .leading, spacing: Spacing.xxs) {
        Text(verbatim: model.title)
          .font(.subheadline)
          .foregroundStyle(Color.primary)
          .lineLimit(2)
          .multilineTextAlignment(.leading)
        Text(verbatim: subtitle)
          .font(.caption)
          .foregroundStyle(Color.secondary)
          .lineLimit(1)
      }
    }
  }

  private var subtitle: String {
    var parts = [model.authorName]
    if let views = CountFormatter.string(from: model.views) {
      parts.append(views)
    }
    // 作者名为空时不能留下前导分隔符。
    return parts.filter { !$0.isEmpty }.joined(separator: " · ")
  }

  private var accessibilityText: String {
    var parts = [model.title, model.authorName]
    if let views = CountFormatter.string(from: model.views) {
      parts.append(views)
    }
    if let duration = DurationFormatter.string(from: model.duration) {
      parts.append(duration)
    }
    return parts.filter { !$0.isEmpty }.joined(separator: " · ")
  }

  @ViewBuilder private var menuContent: some View {
    ForEach(menuActions) { action in
      Button(role: action.isDestructive ? .destructive : nil) {
        action.handler()
      } label: {
        Label(action.title, systemImage: action.systemImage)
      }
    }
  }
}

// MARK: - Previews

private struct VideoCardTransitionDemo: View {
  @Namespace private var namespace

  var body: some View {
    VideoCard(
      model: PreviewFixtures.videos[0],
      menuActions: PreviewFixtures.menuActions,
      transitionSource: .init(id: PreviewFixtures.videos[0].id, in: namespace)
    )
    .padding(Spacing.l)
  }
}

#Preview("VideoCard · grid") {
  ScrollView {
    LazyVGrid(
      columns: [GridItem(.adaptive(minimum: Sizing.cardMinWidth), spacing: Spacing.l)],
      spacing: Spacing.l
    ) {
      ForEach(PreviewFixtures.videos) { video in
        VideoCard(model: video, menuActions: PreviewFixtures.menuActions) {}
      }
    }
    .padding(Spacing.l)
  }
  .previewArtworkLoader()
}

#Preview("VideoCard · plain") {
  ScrollView {
    LazyVGrid(
      columns: [GridItem(.adaptive(minimum: Sizing.cardMinWidth), spacing: Spacing.l)],
      spacing: Spacing.l
    ) {
      ForEach(PreviewFixtures.videos) { video in
        VideoCard(model: video, showsAvatar: false)
      }
    }
    .padding(Spacing.l)
  }
  .previewArtworkLoader()
}

#Preview("VideoCard · transition source") {
  VideoCardTransitionDemo()
    .previewArtworkLoader()
}

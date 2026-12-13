import AliothDesignSystem
import SwiftUI

/// 简介 Tab 的内容：可展开简介、标签、分 P、相关推荐。
///
/// 不自己滚动（外层详情页负责 `ScrollView`），只铺内容。
struct VideoIntroSection: View {
  let detail: VideoDetailModel
  let currentPage: VideoPageModel?
  let onSelectPage: (VideoPageModel) -> Void

  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @State private var isExpanded = false

  private let columns = [
    GridItem(.flexible(), spacing: Spacing.l),
    GridItem(.flexible(), spacing: Spacing.l),
  ]

  var body: some View {
    VStack(alignment: .leading, spacing: Spacing.l) {
      if !detail.descriptionText.isEmpty {
        descriptionBlock
      }
      if !detail.tags.isEmpty {
        tagRail
      }
      if detail.pages.count > 1 {
        pagesSection
      }
      if !detail.related.isEmpty {
        relatedSection
      }
    }
  }

  // MARK: - 简介

  private var descriptionBlock: some View {
    VStack(alignment: .leading, spacing: Spacing.s) {
      Text(verbatim: detail.descriptionText)
        .font(.body)
        .foregroundStyle(Color.primary)
        .lineLimit(isExpanded ? nil : 3)
        .textSelection(.enabled)
        .fixedSize(horizontal: false, vertical: true)

      if needsExpansion {
        Button {
          withAnimation(reduceMotion ? nil : Motion.quick) {
            isExpanded.toggle()
          }
        } label: {
          Text(isExpanded ? "收起" : "展开")
            .font(.subheadline)
            .frame(minHeight: Sizing.minTapTarget, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .foregroundStyle(Color.accentColor)
      }
    }
  }

  /// 短简介不显示展开按钮：三行以内（约 80 个字符）视为不需要。
  private var needsExpansion: Bool {
    detail.descriptionText.count > 80
      || detail.descriptionText.split(separator: "\n").count > 3
  }

  // MARK: - 标签

  private var tagRail: some View {
    ScrollView(.horizontal, showsIndicators: false) {
      HStack(spacing: Spacing.s) {
        ForEach(detail.tags, id: \.self) { tag in
          Badge(tag)
        }
      }
      .padding(.vertical, Spacing.xxs)
    }
  }

  // MARK: - 分 P

  private var pagesSection: some View {
    VStack(alignment: .leading, spacing: Spacing.s) {
      SectionHeader(title: String(localized: "分P"))

      VStack(spacing: 0) {
        ForEach(detail.pages) { page in
          pageRow(page)
          if page.id != detail.pages.last?.id {
            Divider()
          }
        }
      }
    }
  }

  private func pageRow(_ page: VideoPageModel) -> some View {
    let isCurrent = currentPage?.id == page.id
    return Button {
      onSelectPage(page)
    } label: {
      HStack(spacing: Spacing.s) {
        Text(verbatim: "\(page.index)")
          .font(.footnote)
          .monospacedDigit()
          .foregroundStyle(Color.secondary)
          .frame(minWidth: 24, alignment: .leading)

        Text(verbatim: page.title)
          .font(.subheadline)
          .multilineTextAlignment(.leading)
          .lineLimit(2)

        Spacer(minLength: Spacing.s)

        if let duration = DurationFormatter.string(from: page.duration) {
          Text(verbatim: duration)
            .font(.caption)
            .monospacedDigit()
            .foregroundStyle(Color.secondary)
        }

        Image(systemName: isCurrent ? "checkmark.circle.fill" : "circle")
          .foregroundStyle(isCurrent ? Color.accentColor : Color.secondary)
          .accessibilityHidden(true)
      }
      .padding(.vertical, Spacing.s)
      .frame(minHeight: Sizing.minTapTarget)
      .contentShape(Rectangle())
    }
    .buttonStyle(.plain)
    .accessibilityValue(Text(isCurrent ? String(localized: "已选中") : String(localized: "未选中")))
  }

  // MARK: - 相关推荐

  private var relatedSection: some View {
    VStack(alignment: .leading, spacing: Spacing.m) {
      SectionHeader(title: String(localized: "相关推荐"))

      LazyVGrid(columns: columns, alignment: .leading, spacing: Spacing.l) {
        ForEach(detail.related) { item in
          if VideoCardMapper.opensVideoDetail(bvid: item.bvid) {
            NavigationLink(value: Route.video(bvid: item.bvid, cid: item.cid)) {
              VideoCard(model: item, showsAvatar: false)
            }
            .buttonStyle(.plain)
          } else {
            VideoCard(model: item, showsAvatar: false)
          }
        }
      }
    }
  }
}

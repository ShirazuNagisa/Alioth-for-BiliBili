import SwiftUI

/// `#Preview` 专用：不创建 `PlayerModel`、不跑内核时钟，只用普通 SwiftUI 画几条移动的弹幕。
/// 仅用于检查叠加层的观感与详情卡片；真实渲染始终是内核 `BulletLayer.Surface`。
struct DanmakuMockOverlay: View {
  private struct Line: Identifiable {
    let id = UUID()
    let text: String
    let row: Double
    let speed: Double
    let offset: Double
    let size: CGFloat
    let color: Color
  }

  private static let lines = [
    Line(text: "这条弹幕会一直滚过去", row: 0.17, speed: 0.16, offset: 0, size: 17, color: .white),
    Line(text: "前排！", row: 0.35, speed: 0.22, offset: 1.7, size: 15, color: .white),
    Line(text: "高能预警 ⚡️", row: 0.51, speed: 0.13, offset: 3.1, size: 18, color: .yellow),
    Line(text: "2026 年还在看", row: 0.69, speed: 0.19, offset: 5.2, size: 15, color: .white),
    Line(text: "这个剪辑绝了", row: 0.84, speed: 0.11, offset: 2.4, size: 16, color: .pink),
  ]

  var body: some View {
    GeometryReader { proxy in
      TimelineView(.animation) { timeline in
        let now = timeline.date.timeIntervalSinceReferenceDate
        ZStack(alignment: .topLeading) {
          LinearGradient(
            colors: [Color(white: 0.14), Color(white: 0.05)],
            startPoint: .topLeading, endPoint: .bottomTrailing)
          ForEach(Self.lines) { line in
            Text(line.text)
              .font(.system(size: line.size, weight: .semibold))
              .foregroundStyle(line.color)
              .shadow(color: .black.opacity(0.9), radius: 1)
              .offset(x: travel(line, now: now, width: proxy.size.width),
                y: proxy.size.height * line.row)
          }
          previewCard
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
            .padding()
        }
        .clipped()
      }
    }
    .background(Color.black)
    .clipShape(.rect(cornerRadius: 16))
  }

  /// 从右向左循环，用固定文本宽度近似，不需要真实测量。
  private func travel(_ line: Line, now: Double, width: CGFloat) -> CGFloat {
    let span = width + 320
    let phase = (now * line.speed + line.offset).truncatingRemainder(dividingBy: 1)
    return width - span * phase
  }

  private var previewCard: some View {
    VStack(alignment: .leading, spacing: 8) {
      Text("点中弹幕后的详情会出现在这里")
        .font(.subheadline.weight(.medium))
      HStack(spacing: 16) {
        Label("01:15", systemImage: "clock")
        Label("12", systemImage: "hand.thumbsup")
        Label("举报", systemImage: "flag")
      }
      .font(.caption)
      .foregroundStyle(.secondary)
    }
    .padding(16)
    .background(.ultraThinMaterial, in: .rect(cornerRadius: 16))
    .environment(\.colorScheme, .dark)
    .frame(maxWidth: 360)
  }
}

extension DanmakuPreferences {
  /// 预览用实例：写入独立的 suite，避免污染真实设置。
  static func preview() -> DanmakuPreferences {
    DanmakuPreferences(defaults: UserDefaults(suiteName: "com.alioth.preview.danmaku") ?? .standard)
  }
}

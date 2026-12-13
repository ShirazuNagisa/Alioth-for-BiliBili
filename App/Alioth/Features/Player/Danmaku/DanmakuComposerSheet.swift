import AliothDesignSystem
import SwiftUI

/// 发弹幕：≤100 字、滚动/顶部/底部三种模式、18/25 两档字号、14 种预设色。
/// 发送链路由调用方注入（真实实现走 `BiliAPI.postDanmaku`），本视图不接触网络与内核。
struct DanmakuComposerSheet: View {
  typealias Send =
    @MainActor (_ text: String, _ mode: Int, _ color: Int, _ fontSize: Int) async throws -> Void

  /// 打开面板时的播放位置，仅用于显示；真正发送时的 progress 由调用方取当前播放时间。
  let time: Double
  let send: Send

  @AppStorage("dm.writeMode") private var mode = 1
  @AppStorage("dm.writeSize") private var fontSize = 25
  @AppStorage("dm.writeRGB") private var rgb = 0xffffff
  @State private var draft = ""
  @State private var busy = false
  @State private var failure: String?
  @FocusState private var editing: Bool
  @Environment(\.dismiss) private var dismiss

  private static let colors = [
    0xffffff, 0xfe0302, 0xff7204, 0xffaa02, 0xffd302, 0xffff00, 0xa0ee00,
    0x00cd00, 0x019899, 0x4266be, 0x89d5ff, 0xcc0273, 0x222222, 0x9b9b9b,
  ]
  private static let columns = Array(repeating: GridItem(.flexible(), spacing: Spacing.s), count: 7)

  private var trimmed: String { draft.trimmingCharacters(in: .whitespacesAndNewlines) }
  private var canSend: Bool { !busy && !trimmed.isEmpty && draft.count <= 100 }

  var body: some View {
    NavigationStack {
      Form {
        Section {
          TextField("输入弹幕内容", text: $draft, axis: .vertical)
            .lineLimit(1...3)
            .focused($editing)
            .submitLabel(.send)
            .onSubmit { submit() }
            .onChange(of: draft) { _, value in
              if value.count > 100 { draft = String(value.prefix(100)) }
            }
        } header: {
          Text("内容")
        } footer: {
          HStack {
            Text("发送于 \(DurationFormatter.string(from: time))")
            Spacer()
            Text("\(draft.count)/100")
              .monospacedDigit()
          }
        }

        Section {
          Picker("类型", selection: $mode) {
            Text("滚动").tag(1)
            Text("底部").tag(4)
            Text("顶部").tag(5)
          }
          .pickerStyle(.segmented)

          Picker("字号", selection: $fontSize) {
            Text("标准").tag(18)
            Text("大").tag(25)
          }
          .pickerStyle(.segmented)
        } header: {
          Text("样式")
        }

        Section {
          LazyVGrid(columns: Self.columns, spacing: Spacing.s) {
            ForEach(Self.colors, id: \.self) { value in
              colorButton(value)
            }
          }
          .padding(.vertical, Spacing.xxs)
        } header: {
          Text("颜色")
        }
      }
      .navigationTitle("发弹幕")
      .navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarItem(placement: .cancellationAction) {
          Button("取消") { dismiss() }
            .disabled(busy)
        }
        ToolbarItem(placement: .confirmationAction) {
          Button(action: submit) {
            if busy {
              ProgressView()
            } else {
              Text("发送")
            }
          }
          .disabled(!canSend)
        }
      }
      .task {
        // 旧版本可能留下非法档位，先收敛到服务端允许的取值。
        if ![1, 4, 5].contains(mode) { mode = 1 }
        if ![18, 25].contains(fontSize) { fontSize = 25 }
        if !Self.colors.contains(rgb) { rgb = 0xffffff }
        editing = true
      }
    }
    .presentationDetents([.medium, .large])
    .presentationDragIndicator(.visible)
    .interactiveDismissDisabled(busy)
    .alert(
      "发送失败",
      isPresented: Binding(
        get: { failure != nil }, set: { if !$0 { failure = nil } })
    ) {
      Button("好", role: .cancel) { failure = nil }
    } message: {
      Text(failure ?? "")
    }
  }

  private func colorButton(_ value: Int) -> some View {
    Button {
      rgb = value
    } label: {
      Circle()
        .fill(Self.color(value))
        .frame(width: 26, height: 26)
        .overlay {
          if rgb == value {
            Image(systemName: "checkmark")
              .font(.caption2.weight(.bold))
              .foregroundStyle(luminance(value) > 0.65 ? .black : .white)
          }
        }
        .frame(width: Sizing.minTapTarget, height: Sizing.minTapTarget)
        .contentShape(.rect)
    }
    .buttonStyle(.plain)
    .accessibilityLabel(Text(colorName(value)))
    .accessibilityAddTraits(rgb == value ? .isSelected : [])
  }

  @MainActor
  private func submit() {
    guard canSend else { return }
    let text = trimmed
    let mode = self.mode
    let color = self.rgb
    let fontSize = self.fontSize
    busy = true
    Task { @MainActor in
      do {
        try await send(text, mode, color, fontSize)
        draft = ""
        busy = false
        dismiss()
      } catch is CancellationError {
        busy = false
      } catch {
        busy = false
        failure = error.localizedDescription
      }
    }
  }

  private static func color(_ value: Int) -> Color {
    Color(
      red: Double(value >> 16 & 255) / 255,
      green: Double(value >> 8 & 255) / 255,
      blue: Double(value & 255) / 255)
  }

  private func luminance(_ value: Int) -> Double {
    let r = Double(value >> 16 & 255) / 255
    let g = Double(value >> 8 & 255) / 255
    let b = Double(value & 255) / 255
    return 0.2126 * r + 0.7152 * g + 0.0722 * b
  }

  private func colorName(_ value: Int) -> String {
    guard let index = Self.colors.firstIndex(of: value) else { return String(localized: "颜色") }
    return String(localized: "颜色 \(index + 1)")
  }
}

#Preview("发送弹幕") {
  DanmakuComposerSheet(time: 75, send: { _, _, _, _ in })
}

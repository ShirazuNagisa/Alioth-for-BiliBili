import AliothDesignSystem
import SwiftUI

/// 弹幕设置：系统 Form，直接读写 `DanmakuPreferences`（背后是内核沿用的 UserDefaults 键）。
/// 任何一项改动都会立即写盘，正在播放的叠加层通过观察自动重算，无需「保存」。
struct DanmakuSettingsView: View {
  @Bindable var preferences: DanmakuPreferences
  @Environment(\.dismiss) private var dismiss

  private static let areaValues = [0.25, 0.5, 0.75, 1.0]
  private static let speeds = [10.0, 7.0, 5.0]

  var body: some View {
    NavigationStack {
      Form {
        displaySection
        typeSection
        speedSection
        filterSection
        resetSection
      }
      .navigationTitle("弹幕设置")
      .navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarItem(placement: .confirmationAction) {
          Button("完成") { dismiss() }
        }
      }
    }
  }

  // MARK: - 显示

  private var displaySection: some View {
    Section {
      Toggle("弹幕开关", isOn: $preferences.isEnabled)

      VStack(alignment: .leading, spacing: Spacing.xs) {
        LabeledContent("不透明度", value: "\(Int((preferences.opacity * 100).rounded()))%")
        Slider(value: $preferences.opacity, in: 0.2...1, step: 0.05)
          .accessibilityLabel("不透明度")
          .accessibilityValue("\(Int((preferences.opacity * 100).rounded()))%")
      }

      Picker("显示区域", selection: areaBinding) {
        Text("紧凑").tag(Self.areaValues[0])
        Text("标准").tag(Self.areaValues[1])
        Text("大半屏").tag(Self.areaValues[2])
        Text("全屏").tag(Self.areaValues[3])
      }

      Stepper(value: $preferences.fontSize, in: 10...30, step: 1) {
        LabeledContent("内联字号", value: "\(Int(preferences.fontSize)) pt")
      }
      Stepper(value: $preferences.fullFontSize, in: 10...40, step: 1) {
        LabeledContent("全屏字号", value: "\(Int(preferences.fullFontSize)) pt")
      }

      Toggle("点按弹幕查看详情", isOn: $preferences.tapEnabled)
    } header: {
      Text("显示")
    } footer: {
      Text("内联与全屏使用不同字号，互不影响。")
    }
  }

  private var areaBinding: Binding<Double> {
    Binding(
      get: {
        Self.areaValues.min(by: {
          abs($0 - preferences.area) < abs($1 - preferences.area)
        }) ?? 0.5
      },
      set: { preferences.area = $0 })
  }

  // MARK: - 类型

  private var typeSection: some View {
    Section {
      Toggle("滚动弹幕", isOn: hidden(\.hideScroll))
      Toggle("顶部弹幕", isOn: hidden(\.hideTop))
      Toggle("底部弹幕", isOn: hidden(\.hideBottom))
      Toggle("高级弹幕", isOn: hidden(\.hideSpecial))
      Toggle("合并重复弹幕", isOn: $preferences.style.merge)
      Toggle("仅显示白色", isOn: $preferences.style.monochrome)
    } header: {
      Text("弹幕类型")
    } footer: {
      Text("关闭某一类只会隐藏它，不会影响其它类型。")
    }
  }

  private func hidden(_ keyPath: WritableKeyPath<DanmakuStyle, Bool>) -> Binding<Bool> {
    Binding(
      get: { !preferences.style[keyPath: keyPath] },
      set: { preferences.style[keyPath: keyPath] = !$0 })
  }

  // MARK: - 速度

  private var speedSection: some View {
    Section {
      Picker("滚动速度", selection: speedBinding) {
        Text("慢").tag(Self.speeds[0])
        Text("标准").tag(Self.speeds[1])
        Text("快").tag(Self.speeds[2])
      }
    } header: {
      Text("速度")
    } footer: {
      Text("速度越慢，同一条弹幕在画面上停留越久。")
    }
  }

  private var speedBinding: Binding<Double> {
    Binding(
      get: {
        Self.speeds.min(by: {
          abs($0 - preferences.style.duration) < abs($1 - preferences.style.duration)
        }) ?? 7
      },
      set: { preferences.style.duration = $0 })
  }

  // MARK: - 屏蔽

  private var filterSection: some View {
    Section {
      TextField("每行一个关键词", text: $preferences.blocked, axis: .vertical)
        .lineLimit(3...6)
        .textInputAutocapitalization(.never)
        .autocorrectionDisabled()
    } header: {
      Text("屏蔽词")
    } footer: {
      Text("包含关键词的弹幕不会显示，每行一个。")
    }
  }

  // MARK: - 重置

  private var resetSection: some View {
    Section {
      Button("恢复默认设置", role: .destructive) {
        preferences.reset()
      }
    }
  }
}

#Preview("弹幕设置") {
  DanmakuSettingsView(preferences: .preview())
}

import SwiftUI

// Settings panels recreated over the extracted preference stores.
// Keys and value ranges match the backend contracts exactly.

struct DanmakuStylePanelView: View {
  @State private var style = DanmakuStyle.decode(UserDefaults.standard.data(forKey: DanmakuStyle.key) ?? Data())
  @State private var message: String?

  var body: some View {
    Form {
      Section("显示") {
        Toggle("隐藏滚动弹幕", isOn: $style.hideScroll)
        Toggle("隐藏顶部弹幕", isOn: $style.hideTop)
        Toggle("隐藏底部弹幕", isOn: $style.hideBottom)
        Toggle("隐藏特殊弹幕", isOn: $style.hideSpecial)
        Toggle("黑白弹幕", isOn: $style.monochrome)
        Toggle("显示会员标识", isOn: $style.showVIP)
        Toggle("合并重复弹幕", isOn: $style.merge)
        Toggle("固定时长（不随字号）", isOn: $style.fixedVelocity)
        Toggle("顶部/底部转滚动", isOn: $style.convertFixed)
        Toggle("紧凑排布", isOn: $style.dense)
      }
      Section("时长与样式") {
        slider("滚动时长", value: $style.duration, range: 1...50, format: "%.1f 秒")
        slider("静止时长", value: $style.staticDuration, range: 1...50, format: "%.1f 秒")
        slider("行高倍数", value: $style.lineHeight, range: 0.8...3, format: "%.2f")
        slider("描边宽度", value: $style.stroke, range: 0...5, format: "%.1f")
        Stepper("字重 \(style.fontWeight)", value: $style.fontWeight, in: 1...9)
        Stepper("最低权重 \(style.minimumWeight)", value: $style.minimumWeight, in: 0...11)
      }
      Section("过滤") {
        TextField("关键词/正则（每行一个）", text: $style.expressions, axis: .vertical).lineLimit(3...6)
        TextField("屏蔽发送者（每行一个）", text: $style.senders, axis: .vertical).lineLimit(3...6)
      }
      Section {
        Button("保存") {
          do {
            try style.save()
            message = "已保存"
          } catch {
            message = error.localizedDescription
          }
        }
      }
    }
    .navigationTitle("弹幕样式")
    .alert("弹幕样式", isPresented: Binding(get: { message != nil }, set: { if !$0 { message = nil } })) {
      Button("好") {}
    } message: { Text(message ?? "") }
  }

  private func slider(_ title: String, value: Binding<Double>, range: ClosedRange<Double>, format: String) -> some View {
    VStack(alignment: .leading) {
      HStack {
        Text(title)
        Spacer()
        Text(String(format: format, value.wrappedValue)).foregroundStyle(.secondary)
      }
      .font(.subheadline)
      Slider(value: value, in: range)
    }
  }
}

struct PlaybackPreferencesPanelView: View {
  @State private var values = PlayerPreferenceValues.current(.standard)

  var body: some View {
    Form {
      Section("开关（全部偏好）") {
        ForEach(PlayerPreferenceValues.flags, id: \.self) { key in
          Toggle(key, isOn: Binding(
            get: { values.flags[key] ?? false },
            set: { values.flags[key] = $0; persist() }))
        }
      }
      Section("数值范围（全部偏好）") {
        ForEach(PlayerPreferenceValues.limits.keys.sorted(), id: \.self) { key in
          let range = PlayerPreferenceValues.limits[key]!
          VStack(alignment: .leading) {
            HStack {
              Text(key)
              Spacer()
              Text("\(values.numbers[key] ?? 0, format: .number.precision(.fractionLength(0...2)))")
                .foregroundStyle(.secondary)
            }
            .font(.subheadline)
            Slider(
              value: Binding(
                get: { values.numbers[key] ?? range.lowerBound },
                set: { values.numbers[key] = $0 }),
              in: range
            ) { editing in
              if !editing { persist() }
            }
          }
        }
      }
    }
    .navigationTitle("播放偏好")
  }

  private func persist() {
    values.apply(.standard)
  }
}

struct ThemePickerView: View {
  @AppStorage(ThemeSeeds.seedKey) private var seed = 0
  @AppStorage(ThemeSeeds.styleKey) private var styleIndex = 10
  @AppStorage(ThemeSeeds.systemKey) private var systemTint = false

  var body: some View {
    Form {
      Section("主题色") {
        ForEach(Array(ThemeSeeds.colors.enumerated()), id: \.offset) { index, color in
          Button {
            seed = index
          } label: {
            HStack(spacing: 12) {
              Circle()
                .fill(Color(argb: color.value))
                .frame(width: 28, height: 28)
              Text(color.name)
              Spacer()
              if seed == index {
                Image(systemName: "checkmark").foregroundStyle(.secondary)
              }
            }
          }
          .foregroundStyle(.primary)
        }
      }
      Section("调色风格") {
        Picker("风格", selection: $styleIndex) {
          ForEach(Array(ThemeSeeds.styles.enumerated()), id: \.offset) { index, name in
            Text(name).tag(index)
          }
        }
      }
      Section {
        Toggle("跟随系统取色", isOn: $systemTint)
      }
    }
    .navigationTitle("主题颜色")
  }
}

private extension Color {
  init(argb value: Int) {
    let r = Double((value >> 16) & 0xff) / 255
    let g = Double((value >> 8) & 0xff) / 255
    let b = Double(value & 0xff) / 255
    self.init(red: r, green: g, blue: b)
  }
}

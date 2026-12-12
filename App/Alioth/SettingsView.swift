import SwiftUI
import UniformTypeIdentifiers

/// Settings over the extracted NativePrefs storage (same UserDefaults keys as upstream).
struct SettingsView: View {
  @AppStorage("appearance") private var appearance = "system"
  @AppStorage("player.engine") private var engineRaw = "mpv"
  @AppStorage("play.quality") private var quality = 0
  @AppStorage("video.danmaku.enabled") private var bullets = true
  @AppStorage("dm.opacity") private var opacity = 1.0
  @AppStorage("dm.blocked") private var blocked = ""
  @AppStorage("play.rate") private var rate = 1.0

  @State private var exporting = false
  @State private var importing = false
  @State private var exportData = Data()
  @State private var message: String?
  @State private var cacheText = "计算中…"
  @EnvironmentObject private var accounts: AccountContext
  @State private var confirmReset: AboutReset.Scope?

  var body: some View {
    Form {
      Section("外观") {
        NavigationLink { ThemePickerView() } label: {
          Label("主题颜色", systemImage: "paintpalette")
        }
        Picker("外观模式", selection: $appearance) {
          Text("跟随系统").tag("system")
          Text("浅色").tag("light")
          Text("深色").tag("dark")
        }
      }
      Section("播放") {
        Picker("播放内核", selection: $engineRaw) {
          Text("mpv").tag(PlaybackEngineKind.mpv.rawValue)
          Text("AVPlayer").tag(PlaybackEngineKind.avplayer.rawValue)
        }
        Picker("默认画质", selection: $quality) {
          Text("自动").tag(0)
          ForEach(PlaybackOption.qualities, id: \.self) { q in
            Text("\(q)P").tag(q)
          }
        }
        NavigationLink { PlaybackPreferencesPanelView() } label: {
          Label("全部播放偏好", systemImage: "slider.horizontal.3")
        }
        Picker("默认倍速", selection: $rate) {
          ForEach(SpeedPresets.defaults, id: \.self) { Text("\($0.formatted())×").tag($0) }
        }
      }
      Section("弹幕") {
        Toggle("显示弹幕", isOn: $bullets)
        VStack(alignment: .leading) {
          Text("不透明度 \(opacity, format: .number.precision(.fractionLength(2)))")
            .font(.subheadline)
          Slider(value: $opacity, in: 0...1)
        }
        NavigationLink { DanmakuStylePanelView() } label: {
          Label("弹幕样式与过滤", systemImage: "textformat")
        }
        TextField("屏蔽关键词（每行一个）", text: $blocked, axis: .vertical)
          .lineLimit(3...6)
      }
      Section("离线") {
        NavigationLink { DownloadsView() } label: {
          Label("离线缓存", systemImage: "arrow.down.circle")
        }
      }
      Section("存储") {
        HStack {
          Text("图片缓存")
          Spacer()
          Text(cacheText).foregroundStyle(.secondary)
        }
        Button("清除图片缓存", role: .destructive) {
          Task {
            await ArtworkStore.shared.clear()
            await refreshCacheText()
          }
        }
      }
      Section("备份") {
        Button("导出设置") {
          do {
            exportData = try NativePrefs.current().archive()
            exporting = true
          } catch { message = error.localizedDescription }
        }
        Button("从文件恢复…") { importing = true }
      }
      Section("重置") {
        Button("恢复默认设置", role: .destructive) { confirmReset = .preferences }
        Button("重置全部数据与账号", role: .destructive) { confirmReset = .all }
      }
      Section("关于") {
        LabeledContent("Alioth", value: Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "开发构建")
        Text("数据与接口由 LiLite 的移植层提供，界面为 Alioth 原生重建。")
          .font(.footnote).foregroundStyle(.secondary)
      }
    }
    .navigationTitle("设置")
    .task { await refreshCacheText() }
    .fileExporter(
      isPresented: $exporting,
      document: SettingsDocument(data: exportData),
      contentType: .json,
      defaultFilename: "alioth-settings"
    ) { result in
      if case .failure(let error) = result { message = error.localizedDescription }
    }
    .fileImporter(isPresented: $importing, allowedContentTypes: [.json]) { result in
      Task {
        do {
          let url = try result.get()
          let granted = url.startAccessingSecurityScopedResource()
          defer { if granted { url.stopAccessingSecurityScopedResource() } }
          let data = try Data(contentsOf: url, options: .mappedIfSafe)
          let restore = try SettingsRestore(data)
          try restore.apply()
          message = "已恢复设置"
        } catch {
          message = error.localizedDescription
        }
      }
    }
    .confirmationDialog(
      "确定要重置吗？此操作不可撤销。",
      isPresented: Binding(get: { confirmReset != nil }, set: { if !$0 { confirmReset = nil } }),
      presenting: confirmReset
    ) { scope in
      Button("重置", role: .destructive) {
        Task {
          do {
            try await AboutReset.apply(scope, accounts: accounts)
            message = "已重置"
          } catch {
            message = error.localizedDescription
          }
        }
      }
      Button("取消", role: .cancel) {}
    }
    .alert("设置", isPresented: Binding(get: { message != nil }, set: { if !$0 { message = nil } })) {
      Button("好") {}
    } message: {
      Text(message ?? "")
    }
  }

  private func refreshCacheText() async {
    let usage = await ArtworkStore.shared.usage()
    let total = usage.disk + usage.memory
    cacheText = total > 0 ? "\(ByteCountFormatter.string(fromByteCount: Int64(total), countStyle: .file))" : "0 B"
  }
}

private struct SettingsDocument: FileDocument {
  static var readableContentTypes: [UTType] { [.json] }
  var data: Data

  init(data: Data) { self.data = data }

  init(configuration: ReadConfiguration) throws {
    data = configuration.file.regularFileContents ?? Data()
  }

  func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
    FileWrapper(regularFileWithContents: data)
  }
}

import SwiftUI

/// Offline downloads over the extracted Downloads manager.
struct DownloadsView: View {
  @ObservedObject private var downloads = Downloads.shared

  var body: some View {
    Group {
      if downloads.list.isEmpty {
        ContentUnavailableView(
          "暂无离线缓存",
          systemImage: "arrow.down.circle",
          description: Text("在视频页通过「缓存」即可离线观看（登录后）。"))
      } else {
        List {
          ForEach(downloads.list) { item in
            row(item)
          }
        }
      }
    }
    .navigationTitle("离线缓存")
    .alert("下载", isPresented: Binding(get: { downloads.issue != nil }, set: { if !$0 { downloads.issue = nil } })) {
      Button("好") {}
    } message: {
      Text(downloads.issue ?? "")
    }
  }

  private func row(_ item: OfflineVideo) -> some View {
    HStack(spacing: 12) {
      RemoteImage(url: httpsURL(item.cover ?? ""), pixels: 320)
        .frame(width: 96, height: 54)
        .clipShape(.rect(cornerRadius: 8))
      VStack(alignment: .leading, spacing: 4) {
        Text(item.title).font(.subheadline.weight(.medium)).lineLimit(2)
        if !item.part.isEmpty {
          Text(item.part).font(.caption).foregroundStyle(.secondary).lineLimit(1)
        }
        phaseLabel(item)
      }
      Spacer()
      Menu {
        Button(item.phase == .paused ? "继续" : "暂停") {
          Task { await downloads.pause(item, toPaused: item.phase != .paused ? true : false) }
        }
        Button("移除", role: .destructive) {
          Task { await downloads.remove(item) }
        }
      } label: {
        Image(systemName: "ellipsis.circle")
      }
    }
    .padding(.vertical, 4)
  }

  @ViewBuilder
  private func phaseLabel(_ item: OfflineVideo) -> some View {
    switch item.phase {
    case .queued:
      Label("排队中", systemImage: "clock").font(.caption).foregroundStyle(.secondary)
    case .transferring:
      Label("下载中", systemImage: "arrow.down.circle").font(.caption).foregroundStyle(.secondary)
    case .paused:
      Label("已暂停", systemImage: "pause.circle").font(.caption).foregroundStyle(.secondary)
    case .saved:
      Label("已缓存", systemImage: "checkmark.circle").font(.caption).foregroundStyle(.green)
    case .failed:
      Label(item.error ?? "失败", systemImage: "exclamationmark.triangle")
        .font(.caption).foregroundStyle(.red).lineLimit(2)
    }
  }
}

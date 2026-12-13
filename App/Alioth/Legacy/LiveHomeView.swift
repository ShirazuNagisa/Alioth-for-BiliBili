import SwiftUI

/// Live directory: recommended rooms + area chips over the extracted LiveAPI.
struct LiveHomeView: View {
  @EnvironmentObject private var accounts: AccountContext
  @State private var rooms: [LiveRoom] = []
  @State private var areas: [LiveAreaTag] = []
  @State private var busy = false
  @State private var error: String?
  @State private var started = false
  @State private var openedRoom: LiveRoom?

  private let columns = [GridItem(.adaptive(minimum: 168), spacing: 20)]

  var body: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: 16) {
        if !areas.isEmpty {
          ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 10) {
              Button("推荐") { Task { await loadRooms(area: nil, child: nil) } }
                .buttonStyle(.glass)
              ForEach(areas) { area in
                Button(area.name) { Task { await loadRooms(area: area.parent, child: String(area.area)) } }
                  .buttonStyle(.glass)
              }
            }
            .padding(.horizontal, 20)
          }
        }
        LazyVGrid(columns: columns, spacing: 20) {
          ForEach(rooms) { room in
            Button { openedRoom = room } label: {
              roomCard(room)
            }
            .buttonStyle(.plain)
          }
        }
        .padding(.horizontal, 20)
        if busy { ProgressView().frame(maxWidth: .infinity).padding() }
      }
      .padding(.vertical, 16)
    }
    .navigationTitle("直播")
    .navigationDestination(item: $openedRoom) { room in
      LiveRoomView(room: room)
    }
    .refreshable { await loadRooms(area: nil, child: nil) }
    .task {
      guard !started else { return }
      started = true
      await loadAreas()
      await loadRooms(area: nil, child: nil)
      #if DEBUG
      if UserDefaults.standard.bool(forKey: "alioth.openLiveRoom") {
        openedRoom = rooms.first
      }
      #endif
    }
    .alert("加载失败", isPresented: Binding(get: { error != nil }, set: { if !$0 { error = nil } })) {
      Button("好") {}
    } message: {
      Text(error ?? "")
    }
  }

  @ViewBuilder
  private func roomCard(_ room: LiveRoom) -> some View {
    VStack(alignment: .leading, spacing: 8) {
      RemoteImage(url: httpsURL(room.cover ?? room.system_cover ?? ""), pixels: 640)
        .aspectRatio(16 / 9, contentMode: .fit)
        .clipShape(.rect(cornerRadius: 14))
      Text(room.title).font(.subheadline.weight(.medium)).lineLimit(2)
        .frame(maxWidth: .infinity, alignment: .leading)
      if let uname = room.uname {
        Text(uname).font(.caption).foregroundStyle(.secondary).lineLimit(1)
      }
    }
  }

  private func loadAreas() async {
    areas = (try? await BiliAPI.shared.liveSubareas(parent: 0, owner: accounts.state.active)) ?? []
  }

  private func loadRooms(area: Int?, child: String?) async {
    guard !busy else { return }
    busy = true
    defer { busy = false }
    do {
      let page = try await BiliAPI.shared.rooms(area: area, child: child, page: 1)
      rooms = page.items
      error = nil
    } catch {
      self.error = error.localizedDescription
    }
  }
}

extension LiveRoom: Hashable {
  func hash(into hasher: inout Hasher) { hasher.combine(roomid) }
  static func == (lhs: LiveRoom, rhs: LiveRoom) -> Bool { lhs.roomid == rhs.roomid }
}

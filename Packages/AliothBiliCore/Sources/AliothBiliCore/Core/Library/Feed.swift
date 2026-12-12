// Split from LiLite Sources/PiliNative/Library/Feed.swift lines 3-123: Shelf + FeedModel only;
// all views stay in the app layer. screenEdges is injected by the app layer instead of
// reading UIScreen here (upstream: MobileFeed.screenEdges()).
import Foundation
import Observation

enum Shelf: String, CaseIterable {
  case recommended = "推荐"
  case popular = "热门"
}
/// Observed property by property: the feed redraws when its videos change, and only the footer
/// when a page starts or stops loading (as an ObservableObject every flag re-rendered the feed).
@MainActor @Observable
final class FeedModel {
  /// Screen pixel edges reported to the mobile feed API. The app layer sets the real
  /// UIScreen value at launch; (1080, 2400) is the upstream fallback.
  var screenEdges: (short: Int, long: Int) = (1080, 2400)
  private(set) var videos: [Video] = []
  @ObservationIgnored private var positions: [String: Int] = [:]
  @ObservationIgnored private var contentRevision = 0
  var error: String?
  var busy = false
  var finished = false
  @ObservationIgnored private var retainedStart: String?
  private(set) var retainedIndex: Int?
  var autoCursor:Int?
  @ObservationIgnored private(set) var loaded = false
  @ObservationIgnored private var page = 0
  @ObservationIgnored private var token = UUID()
  @ObservationIgnored private var emptyRun = 0
  private struct Request { let shelf:Shelf, reset:Bool, page:Int }
  @ObservationIgnored private var failed:Request?
  /// A next page that came back while the list was moving, put in once it stops (or once the
  /// reader is about to run out). Putting a page in costs 80–150 ms on an iPad's five columns,
  /// one hitch per page right in the middle of a fling.
  @ObservationIgnored private var held: (() -> Void)?
  @ObservationIgnored var moving = false { didSet { if !moving { releaseHeld() } } }
  @ObservationIgnored var nearBottom = false { didSet { if nearBottom { releaseHeld() } } }
  private func releaseHeld() {
    guard let apply = held else { return }
    held = nil
    apply()
  }
  private func setVideos(_ value: [Video]) {
    positions.removeAll(keepingCapacity: true)
    for (index, video) in value.enumerated() { positions[video.id] = index }
    videos = value
    contentRevision &+= 1
    let index = retainedStart.flatMap { positions[$0] }
    if retainedIndex != index { retainedIndex = index }
  }
  func covers(after video: Video) -> ArraySlice<Video> {
    guard let index = positions[video.id] else { return [] }
    return videos[(index + 1)..<min(videos.count, index + 7)]
  }
  func remove(where match: (Video) -> Bool) {
    let kept = videos.filter { !match($0) }
    if kept.count != videos.count { setVideos(kept) }
  }
  func restore(_ video: Video, at index: Int) {
    var list = videos
    CardPreferenceMutation.restore(video, at: index, to: &list)
    setVideos(list)
  }
  func load(_ shelf: Shelf, reset: Bool) async {
    guard !Task.isCancelled else { return }
    if !reset && (busy || finished || held != nil) { return }
    await fetch(Request(shelf:shelf,reset:reset,page:reset ? 1:page+1))
  }
  func retry(_ shelf:Shelf) async {
    guard !busy, !Task.isCancelled else{return}
    if let failed,failed.shelf==shelf {await fetch(failed)}
    else {await load(shelf,reset:videos.isEmpty)}
  }
  private func fetch(_ request:Request) async {
    let shelf=request.shelf,reset=request.reset,next=request.page
    let mobile = UserDefaults.standard.object(forKey: "feed.mobile") as? Bool ?? true
    let filterSource:RecommendationFilter.Source = shelf == .popular ? .hotOrRank
      : mobile ? .mobileFeed:.feed
    let t = UUID()
    token = t
    held = nil
    busy = true
    error = nil
    failed = nil
    defer { if token == t { busy = false } }
    do {
      func request(_ number: Int) async throws -> (items: [Video], next: String?) {
        let b = try await (shelf == .recommended
          ? BiliAPI.shared.recommendations(number, mobile: mobile, screen: screenEdges)
          : BiliAPI.shared.popular(number))
        return (b.items, b.next)
      }
      let batch = try await request(next)
      guard token == t, !Task.isCancelled else { return }
      let last = next
      let previous = videos
      let revision = contentRevision
      let keepPrevious = reset && shelf == .recommended
        && (UserDefaults.standard.object(forKey: "feed.keepPrevious") as? Bool ?? true)
      let filtering = Task.detached(priority: .userInitiated) {
        var seen = Set(reset ? [] : previous.map(\.id))
        let policy = RecommendationFilter()
        let fresh = batch.items.filter {
          !Task.isCancelled && policy.allows($0, from: filterSource) && seen.insert($0.id).inserted
        }
        let old = keepPrevious ? previous.prefix(previous.count > 200 ? 50 : previous.count).filter {
          !Task.isCancelled && seen.insert($0.id).inserted && policy.allows($0, from: filterSource)
        } : []
        return ((reset ? [] : previous) + fresh + old, old.first?.id, !fresh.isEmpty)
      }
      let result = await withTaskCancellationHandler { await filtering.value } onCancel: { filtering.cancel() }
      guard token == t, revision == contentRevision, !Task.isCancelled else { return }
      let apply = { [self] in
        guard token == t, revision == contentRevision else { return }
        if reset { retainedStart = result.1; emptyRun = 0 }
        setVideos(result.0)
        page = last
        // The original keeps loading recommendations as the list scrolls even when a page is
        // filtered away; stop auto-loading only after a few empty pages in a row.
        emptyRun = result.2 ? 0 : emptyRun + 1
        let keepGoing = shelf == .recommended ? emptyRun < 3 : result.2
        autoCursor = keepGoing && batch.next != nil ? last + 1 : nil
        finished = batch.next == nil
        loaded = true
      }
      if !reset, moving, !nearBottom { held = apply } else { apply() }
    } catch { if token == t && !Task.isCancelled { failed=request;self.error=error.localizedDescription } }
  }
}

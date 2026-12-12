// Split from LiLite Sources/PiliNative/Playback/Theater.swift lines 448-452: piliStartPictureInPicture notification name; theater UI/coordinator stay in the app layer.
import Foundation

extension Notification.Name {
  /// Posted with the `AVPlayer` whose inline player should enter picture in picture.
  static let piliStartPictureInPicture = Notification.Name("PiliNative.startPictureInPicture")
}
/// The app-started picture in picture shares the player view controller's lifecycle handling.

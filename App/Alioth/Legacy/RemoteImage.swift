import SwiftUI
import UIKit

/// ArtworkStore-backed image view (decoded-image cache lives in the media layer).
struct RemoteImage: View {
  let url: URL?
  var pixels: Int = 1024

  @State private var image: UIImage?

  var body: some View {
    ZStack {
      if let image {
        Image(uiImage: image)
          .resizable()
          .aspectRatio(contentMode: .fill)
      } else {
        Rectangle().fill(.quaternary)
          .overlay {
            Image(systemName: "photo")
              .foregroundStyle(.secondary)
          }
      }
    }
    .clipped()
    .task(id: url) {
      guard let url else { image = nil; return }
      if let cached = ArtworkStore.cachedImage(url, pixels: pixels) {
        image = cached
        return
      }
      image = try? await ArtworkStore.shared.image(url, pixels: pixels)
    }
  }
}

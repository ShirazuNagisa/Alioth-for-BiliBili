// Split from LiLite Sources/PiliNative/Discover/AppLinkPage.swift: only the returnHome
// notification name used by the backend reset flow; the page view is recreated in the app layer
// (remove this placeholder when AppLinkPage view lands).
import Foundation

struct AppLinkPage {
  static let returnHome = Notification.Name("pili.routes.returnHome")
}

// Split from LiLite Sources/PiliNative/Settings/SettingsWidePane.swift (view stays upstream).
import Foundation
enum SettingsPane: String, Identifiable, CaseIterable {
  case general = "全部设置"
  case account = "账号与隐私"
  case recommendations = "推荐"
  case video = "画面与音轨"
  case play = "播放控制"
  case danmaku = "弹幕"
  case replies = "评论"
  case dynamics = "动态"
  case style = "外观和布局"
  case extra = "其他设置"
  case webdav = "WebDAV 备份"
  case about = "关于"
  var id: Self { self }
  var icon: String {
    switch self {
    case .general: "magnifyingglass"
    case .account: "person.crop.circle"
    case .recommendations: "star"
    case .video: "film"
    case .play: "play.rectangle"
    case .danmaku: "text.bubble"
    case .replies: "bubble.left"
    case .dynamics: "person.2"
    case .style: "paintbrush"
    case .extra: "slider.horizontal.3"
    case .webdav: "externaldrive"
    case .about: "info.circle"
    }
  }
}

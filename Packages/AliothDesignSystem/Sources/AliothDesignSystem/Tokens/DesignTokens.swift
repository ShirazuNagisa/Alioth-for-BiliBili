import SwiftUI

/// 间距刻度。全部落在 4pt 网格上，组件只引用语义名，不写裸数值。
public enum Spacing {
  public static let xxs: CGFloat = 2
  public static let xs: CGFloat = 4
  public static let s: CGFloat = 8
  public static let m: CGFloat = 12
  public static let l: CGFloat = 16
  public static let xl: CGFloat = 24
  public static let xxl: CGFloat = 32
}

/// 圆角刻度。
///
/// 实际形状优先用 `ConcentricRectangle`，让它跟随外层容器同心收缩；
/// 这里的数值是「没有容器可参照时」的兜底半径（`.concentric(minimum: .fixed(...))`）。
public enum CornerRadius {
  public static let badge: CGFloat = 6
  public static let control: CGFloat = 12
  public static let card: CGFloat = 16
  public static let floating: CGFloat = 24
}

/// 尺寸刻度。
public enum Sizing {
  /// HIG 最小可点区域。
  public static let minTapTarget: CGFloat = 44
  public static let avatarSmall: CGFloat = 20
  public static let avatarMedium: CGFloat = 28
  /// 根页面标题栏的头像（Apple Music 式）。
  public static let avatarHeader: CGFloat = 36
  public static let avatarLarge: CGFloat = 44
  /// 视频封面固定 16:9。
  public static let coverAspectRatio: CGFloat = 16.0 / 9.0
  /// 卡片网格的 `GridItem(.adaptive(minimum:))` 下限；更窄就自动减列。
  ///
  /// 取 150 是为了在**最窄的 iOS 26 设备（375pt）上仍然保证双列**：
  /// 375 − 左右各 16 边距 − 16 列间距 = 327，单列 163.5 ≥ 150。
  /// 168 会在 375pt 上退化成单列，不符合首页「双列卡片」的要求。
  /// iPad 上 adaptive 会自动加列，届时可按需要封顶列数。
  public static let cardMinWidth: CGFloat = 150
  /// 预览用图片生成的上限，避免 `#Preview` 里每次都画大图。
  public static let previewArtworkMaxEdge: CGFloat = 512
}

/// 动效刻度。只用系统弹簧；Reduce Motion 打开时调用方传 `nil`。
public enum Motion {
  public static let quick: Animation = .snappy
  public static let standard: Animation = .smooth
  public static let emphasized: Animation = .spring(duration: 0.5, bounce: 0.15)
}

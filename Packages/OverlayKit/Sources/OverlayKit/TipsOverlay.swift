import SwiftUI

/// 设备物理朝向（基于加速计判断），独立于 UI 方向锁。
/// 用于 F-13：UI 锁定 portrait，但文字反向旋转以匹配用户手持方向。
public enum PhysicalOrientation: Sendable, Equatable {
    case portrait
    case landscapeLeft   // home 键在左
    case landscapeRight  // home 键在右

    /// 文字反向旋转角度（SwiftUI .rotationEffect）。
    /// Text rotation turns: portrait=0, left=-0.25, right=0.25.
    public var textRotation: Angle {
        switch self {
        case .portrait:        return .degrees(0)
        case .landscapeLeft:   return .degrees(-90)
        case .landscapeRight:  return .degrees(90)
        }
    }

    public var isLandscape: Bool { self != .portrait }
}

/// Tips 文字层（F-10）。多行 tips，可隐藏、可调透明度、随设备朝向反向旋转。
public struct TipsOverlay: View {
    let lines: [String]
    let opacity: Double
    let visible: Bool
    let orientation: PhysicalOrientation

    public init(lines: [String],
                opacity: Double = 0.8,
                visible: Bool = true,
                orientation: PhysicalOrientation = .portrait) {
        self.lines = lines
        self.opacity = opacity
        self.visible = visible
        self.orientation = orientation
    }

    public var body: some View {
        if visible, !lines.isEmpty {
            VStack(alignment: .leading, spacing: 4) {
                ForEach(Array(lines.enumerated()), id: \.offset) { _, line in
                    Text(line)
                        .font(.caption)
                        .foregroundStyle(OverlayTokens.warmWhite)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)
                }
            }
            .padding(10)
            .background(OverlayTokens.bg.opacity(0.4), in: RoundedRectangle(cornerRadius: 8))
            .opacity(opacity)
            .rotationEffect(orientation.textRotation)
            .animation(.easeInOut(duration: 0.3), value: orientation)
        }
    }
}

import SwiftUI

/// Shared color palette.
///
/// Previously co-located with `OpacitySlider`. After the "remove opacity panel" cleanup
/// `OpacitySlider` 已废弃；为避免误用，把 tokens 独立成自己的文件，
/// `OpacitySlider.swift` 整文件删除。
public enum OverlayTokens {
    public static let bg          = Color(red: 0x0A/255, green: 0x0A/255, blue: 0x0A/255)
    public static let warmWhite   = Color(red: 0xF5/255, green: 0xF0/255, blue: 0xEB/255)
    public static let gold        = Color(red: 0xB8/255, green: 0xA0/255, blue: 0x80/255)
    /// iOS systemYellow `#FFCC00`（zoom-arc-trigger-v2 §3）— ZoomArc 高亮 / chip 描边。
    public static let yellow      = Color(red: 0xFF/255, green: 0xCC/255, blue: 0x00/255)
}

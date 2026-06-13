import Foundation
import Catalog

/// 规则引擎：信号（pose/face/saliency/horizon）→ N 行 tips 文本。
///
/// **MVP**: 直接把 `composition.tips` 切行返回；不跑任何推理。
/// **v1.1**: 用 Vision 信号融合 catalog 模板（SDD T-51）。
public struct CompositionAdvisor: Sendable {

    public init() {}

    public func advise(for composition: Composition, english: Bool = false) -> [String] {
        composition.tipLines(english: english)
    }
}

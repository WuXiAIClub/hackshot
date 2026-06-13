import SwiftUI
import UIKit
import Catalog

/// 从主 bundle 的 `compositions/` 子目录加载 PNG/JPG 资源为 UIImage。
/// catalog.json 路径形如 `compositions/fibonacci_guide.png`，已剥离 Flutter 的 `assets/` 前缀。
///
/// Supports English-asset fallback (`_en.png` family) and pose layers.
public enum CompositionResourceLoader {

    /// 按文件相对路径（含扩展名）加载。
    /// `relativePath` 例：`"compositions/fibonacci_guide.png"`。
    public static func image(relativePath: String, bundle: Bundle = .main) -> UIImage? {
        let ns = relativePath as NSString
        let ext = ns.pathExtension
        let subdir = (ns.deletingLastPathComponent.isEmpty ? nil : ns.deletingLastPathComponent)
        let base = (ns.lastPathComponent as NSString).deletingPathExtension

        if let url = bundle.url(forResource: base, withExtension: ext, subdirectory: subdir) {
            return UIImage(contentsOfFile: url.path)
        }
        // fallback：扁平查找（万一 Xcode 把 subdirectory 拉平）
        if let url = bundle.url(forResource: base, withExtension: ext) {
            return UIImage(contentsOfFile: url.path)
        }
        return nil
    }

    // MARK: - Convenience: Composition + english fallback

    public static func guideImage(for c: Composition,
                                  english: Bool = false,
                                  bundle: Bundle = .main) -> UIImage? {
        image(relativePath: c.localizedGuide(english: english), bundle: bundle)
    }

    public static func photoImage(for c: Composition,
                                  english: Bool = false,
                                  bundle: Bundle = .main) -> UIImage? {
        image(relativePath: c.localizedPhoto(english: english), bundle: bundle)
    }

    public static func thumbImage(for c: Composition,
                                  english: Bool = false,
                                  bundle: Bundle = .main) -> UIImage? {
        image(relativePath: c.localizedThumb(english: english), bundle: bundle)
    }

    /// 单一 pose 图层（不含 multi-variant）。
    public static func poseImage(for c: Composition,
                                 english: Bool = false,
                                 bundle: Bundle = .main) -> UIImage? {
        guard let p = c.localizedPose(english: english) else { return nil }
        return image(relativePath: p, bundle: bundle)
    }
}

import Foundation

/// A single composition entry. Fields mirror the upstream catalog.json snapshot.
/// 详见 SDD §1.5 / §5.4（Codable 兼容性）。
///
/// Field reference:
/// - `tips` 为多行字符串（`\n` 分隔），中文。
/// - `tipsEn`：v2 schema 字段，缺失时 `localizedTips(english:)` 回退到中文。
/// - `category`：构图分类（如 "经典构图" / "黄金比例" / "表情引导"），用于 picker 分组。
/// - `guideEn` / `photoEn` / `thumbEn` / `poseEn`：英文环境的资源覆盖。缺失则回退到中文版。
/// - `pose`：单一 pose 示意图层（在 guide 之上再叠一层）。
/// - `poses`：多 variant pose（目前只有 fibonacci，含 standing/sitting/walking）。
public struct Composition: Codable, Identifiable, Hashable, Sendable {
    public let id: String
    public let name: String
    public let nameEn: String
    public let guide: String
    public let photo: String
    public let thumb: String
    public let tips: String
    public let tipsEn: String?
    public let category: String?
    public let guideEn: String?
    public let photoEn: String?
    public let thumbEn: String?
    public let pose: String?
    public let poseEn: String?
    public let poses: [PoseVariant]?

    enum CodingKeys: String, CodingKey {
        case id, name
        case nameEn = "name_en"
        case guide, photo, thumb, tips
        case tipsEn = "tips_en"
        case category
        case guideEn = "guide_en"
        case photoEn = "photo_en"
        case thumbEn = "thumb_en"
        case pose
        case poseEn = "pose_en"
        case poses
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.id        = try c.decode(String.self, forKey: .id)
        self.name      = try c.decode(String.self, forKey: .name)
        self.nameEn    = try c.decodeIfPresent(String.self, forKey: .nameEn) ?? ""
        self.guide     = try c.decode(String.self, forKey: .guide)
        self.photo     = try c.decode(String.self, forKey: .photo)
        self.thumb     = try c.decode(String.self, forKey: .thumb)
        self.tips      = try c.decodeIfPresent(String.self, forKey: .tips) ?? ""
        self.tipsEn    = try c.decodeIfPresent(String.self, forKey: .tipsEn)
        self.category  = try c.decodeIfPresent(String.self, forKey: .category)
        self.guideEn   = try c.decodeIfPresent(String.self, forKey: .guideEn)
        self.photoEn   = try c.decodeIfPresent(String.self, forKey: .photoEn)
        self.thumbEn   = try c.decodeIfPresent(String.self, forKey: .thumbEn)
        self.pose      = try c.decodeIfPresent(String.self, forKey: .pose)
        self.poseEn    = try c.decodeIfPresent(String.self, forKey: .poseEn)
        self.poses     = try c.decodeIfPresent([PoseVariant].self, forKey: .poses)
    }

    public init(id: String, name: String, nameEn: String,
                guide: String, photo: String, thumb: String,
                tips: String, tipsEn: String? = nil,
                category: String? = nil,
                guideEn: String? = nil, photoEn: String? = nil,
                thumbEn: String? = nil,
                pose: String? = nil, poseEn: String? = nil,
                poses: [PoseVariant]? = nil) {
        self.id = id; self.name = name; self.nameEn = nameEn
        self.guide = guide; self.photo = photo; self.thumb = thumb
        self.tips = tips; self.tipsEn = tipsEn
        self.category = category
        self.guideEn = guideEn; self.photoEn = photoEn; self.thumbEn = thumbEn
        self.pose = pose; self.poseEn = poseEn
        self.poses = poses
    }
}

public struct PoseVariant: Codable, Hashable, Sendable {
    public let id: String
    public let pose: String
    public init(id: String, pose: String) { self.id = id; self.pose = pose }
}

public extension Composition {
    var hasPose: Bool { pose != nil || poseEn != nil || !(poses?.isEmpty ?? true) }

    /// 默认 pose（用于无 variant 的情形）。
    /// 注意：multi-variant（如 fibonacci）只有 `poses[]`，此处返回第一个。
    var defaultPose: String? { pose ?? poses?.first?.pose }

    /// 中/英显示名。英文缺失则回退到中文。
    func displayName(english: Bool) -> String {
        guard english else { return name }
        return nameEn.isEmpty ? name : nameEn
    }

    /// 中/英 tips。英文 (`tipsEn`) 缺失则回退到中文 `tips`（SDD §5.3 历史债）。
    func localizedTips(english: Bool) -> String {
        if english, let t = tipsEn, !t.isEmpty { return t }
        return tips
    }

    /// 把 tips 多行字符串切分成 3 条（或 catalog 实际行数）。
    func tipLines(english: Bool = false) -> [String] {
        localizedTips(english: english)
            .split(separator: "\n", omittingEmptySubsequences: true)
            .map { String($0).trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
    }

    // MARK: - Localized resource paths (Flutter parity)
    /// 镜像 Flutter `CompositionItem.localizedGuide` 等：英文环境优先用 `_en`，缺失回退中文。
    func localizedGuide(english: Bool) -> String {
        (english ? guideEn : nil) ?? guide
    }
    func localizedPhoto(english: Bool) -> String {
        (english ? photoEn : nil) ?? photo
    }
    func localizedThumb(english: Bool) -> String {
        (english ? thumbEn : nil) ?? thumb
    }
    /// 单一 pose 的本地化（不含 multi-variant；variant 由调用方按 id 选）。
    func localizedPose(english: Bool) -> String? {
        (english ? poseEn : nil) ?? pose
    }

    /// 资源 bundle 子路径（不含扩展名 + 含扩展名两种）。
    /// catalog.json 里现存路径形如 `compositions/fibonacci_guide.png`。
    var guideResourceName: String { (guide as NSString).lastPathComponent }
    var photoResourceName: String { (photo as NSString).lastPathComponent }
    var thumbResourceName: String { (thumb as NSString).lastPathComponent }
}

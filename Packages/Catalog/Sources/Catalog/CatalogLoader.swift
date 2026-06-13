import Foundation

public enum CatalogLoaderError: Error, CustomStringConvertible {
    case fileNotFound(name: String)
    case decodingFailed(underlying: Error)

    public var description: String {
        switch self {
        case .fileNotFound(let n): return "Catalog file not found: \(n)"
        case .decodingFailed(let e): return "Catalog decode failed: \(e)"
        }
    }
}

/// 从 App bundle 加载 `compositions/catalog.json`。
///
/// 资源迁移规则（SDD §3.1 / T-02）：
/// - Asset layout: `assets/compositions/*` → iOS bundle `compositions/*`
/// - catalog.json 字段中的 `assets/` 前缀已在 dev 迁移脚本中去除
///
/// 缓存策略：首次 `loadCached()` 后结果常驻内存；后续调用 O(1)。
public final class CatalogLoader {
    private let bundle: Bundle
    private var cached: [Composition]?

    public init(bundle: Bundle = .main) {
        self.bundle = bundle
    }

    /// 加载并解码 catalog.json（无缓存）。
    ///
    /// 资源解析策略（带 fallback，对抗 XcodeGen `type: folder` 在不同版本下的行为差异）：
    /// 1) 先尝试带子目录：`compositions/catalog.json`（folder reference 生效时）
    /// 2) fallback 到 bundle 根：`catalog.json`（被打平为扁平资源时）
    public func load(resource: String = "catalog",
                     subdirectory: String? = "compositions") throws -> [Composition] {
        // 1) 带子目录
        var url = bundle.url(forResource: resource,
                             withExtension: "json",
                             subdirectory: subdirectory)
        // 2) fallback：扁平
        if url == nil {
            url = bundle.url(forResource: resource, withExtension: "json")
        }
        guard let resolved = url else {
            throw CatalogLoaderError.fileNotFound(
                name: "\(subdirectory.map { $0 + "/" } ?? "")\(resource).json")
        }
        let data = try Data(contentsOf: resolved)
        do {
            return try JSONDecoder().decode([Composition].self, from: data)
        } catch {
            throw CatalogLoaderError.decodingFailed(underlying: error)
        }
    }

    /// 缓存版：第一次解码，后续直接返回内存副本。
    public func loadCached() throws -> [Composition] {
        if let c = cached { return c }
        let items = try load()
        cached = items
        return items
    }

    /// 清缓存（测试用）。
    public func invalidate() { cached = nil }

    /// 查询 composition 对应资源 bundle URL（guide/photo/thumb）。
    /// 资源在 bundle 中通常位于 `compositions/` 子目录下；同样带扁平 fallback。
    public func resourceURL(for filename: String,
                            subdirectory: String? = "compositions") -> URL? {
        let ext = (filename as NSString).pathExtension
        let base = (filename as NSString).deletingPathExtension
        // 1) 带子目录
        if let u = bundle.url(forResource: base, withExtension: ext, subdirectory: subdirectory) {
            return u
        }
        // 2) fallback：扁平
        return bundle.url(forResource: base, withExtension: ext)
    }
}

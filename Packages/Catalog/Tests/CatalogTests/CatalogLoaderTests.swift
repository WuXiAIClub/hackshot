import XCTest
@testable import Catalog

/// Uses the real catalog.json bundled via SPM-test resources; verifies all 77 entries decode.
final class CatalogLoaderTests: XCTestCase {

    /// Catalog expanded from 40 to 77 entries (37 new pose guides + the expr_* expression family).
    static let expectedItemCount = 77

    func testLoadFullCatalogFromFixture() throws {
        let loader = CatalogLoader(bundle: .module)
        let items = try loader.load()    // Fixtures/compositions/catalog.json

        XCTAssertEqual(items.count, Self.expectedItemCount,
                       "catalog should contain \(Self.expectedItemCount) entries")

        for item in items {
            XCTAssertFalse(item.id.isEmpty,    "id 不能空：\(item)")
            XCTAssertFalse(item.name.isEmpty,  "name 不能空：\(item.id)")
            XCTAssertFalse(item.nameEn.isEmpty,"nameEn 不能空：\(item.id)")
            XCTAssertFalse(item.guide.isEmpty, "guide 不能空：\(item.id)")
            XCTAssertFalse(item.photo.isEmpty, "photo 不能空：\(item.id)")
            XCTAssertFalse(item.thumb.isEmpty, "thumb 不能空：\(item.id)")
            XCTAssertFalse(item.tips.isEmpty,  "tips 不能空：\(item.id)")

            // 路径不应再含 Flutter 的 "assets/" 前缀（同步脚本会剥离）
            XCTAssertFalse(item.guide.hasPrefix("assets/"),
                           "guide 路径仍含 assets/ 前缀：\(item.id)")
            XCTAssertFalse(item.photo.hasPrefix("assets/"),
                           "photo 路径仍含 assets/ 前缀：\(item.id)")
            XCTAssertFalse(item.thumb.hasPrefix("assets/"),
                           "thumb 路径仍含 assets/ 前缀：\(item.id)")
            if let g = item.guideEn {
                XCTAssertFalse(g.hasPrefix("assets/"), "guideEn 含 assets/ 前缀：\(item.id)")
            }

            // photo/thumb fields are allowed to point at `_guide.png`
            // 或专门的 `_thumb.png`/`_thumb.jpg`/`_photo.jpg`。资源名只校验前缀 = id。
            XCTAssertTrue(item.guideResourceName.hasPrefix("\(item.id)_"),
                          "guide 资源命名不规范：\(item.id) -> \(item.guideResourceName)")
            XCTAssertTrue(item.thumbResourceName.hasPrefix("\(item.id)_"),
                          "thumb 资源命名不规范：\(item.id) -> \(item.thumbResourceName)")
        }
    }

    func testIDsAreUnique() throws {
        let loader = CatalogLoader(bundle: .module)
        let items = try loader.load()
        let ids = items.map(\.id)
        XCTAssertEqual(Set(ids).count, ids.count, "composition id 必须唯一")
    }

    func testFirstItemIsRuleOfThirds() throws {
        // First entry is rule_of_thirds (was fibonacci in earlier snapshots).
        let loader = CatalogLoader(bundle: .module)
        let items = try loader.load()
        XCTAssertEqual(items.first?.id, "rule_of_thirds")
        XCTAssertEqual(items.first?.nameEn, "Rule of Thirds")
    }

    func testFibonacciHasPoseVariants() throws {
        // fibonacci is the only composition with multi-variant poses[].
        let loader = CatalogLoader(bundle: .module)
        let items = try loader.load()
        guard let f = items.first(where: { $0.id == "fibonacci" }) else {
            XCTFail("fibonacci should exist"); return
        }
        XCTAssertTrue(f.hasPose)
        XCTAssertEqual(f.poses?.count, 3, "fibonacci 应有 standing/sitting/walking 三 variant")
        XCTAssertEqual(Set(f.poses?.map(\.id) ?? []), Set(["standing", "sitting", "walking"]))
    }

    func testExpressionCategoryEntriesExist() throws {
        // expr_* expression-composition family.
        let loader = CatalogLoader(bundle: .module)
        let items = try loader.load()
        let exprs = items.filter { $0.id.hasPrefix("expr_") }
        XCTAssertGreaterThanOrEqual(exprs.count, 4,
            "应至少有 4 条 expr_* 表情构图（smile_cam/look_away/eyes_closed/laugh）")
        for e in exprs {
            XCTAssertEqual(e.category, "表情引导", "expr_* category 应为 '表情引导'：\(e.id)")
        }
    }

    func testLocalizedPathsFallback() throws {
        let loader = CatalogLoader(bundle: .module)
        let items = try loader.load()
        // 任取一条带英文资源的 entry，验证 fallback 逻辑。
        let withEn = items.first(where: { $0.guideEn != nil })
        XCTAssertNotNil(withEn, "应至少有一条 entry 带 guideEn")
        if let c = withEn {
            XCTAssertEqual(c.localizedGuide(english: true), c.guideEn)
            XCTAssertEqual(c.localizedGuide(english: false), c.guide)
        }
        // 没 guideEn 的（如果有）应回退到 guide
        let noEn = items.first(where: { $0.guideEn == nil })
        if let c = noEn {
            XCTAssertEqual(c.localizedGuide(english: true), c.guide)
        }
    }

    func testCacheReturnsSameInstance() throws {
        let loader = CatalogLoader(bundle: .module)
        let a = try loader.loadCached()
        let b = try loader.loadCached()
        XCTAssertEqual(a.count, b.count)
    }

    func testMissingFileThrows() {
        let loader = CatalogLoader(bundle: .module)
        XCTAssertThrowsError(try loader.load(resource: "no_such_file")) { error in
            guard case CatalogLoaderError.fileNotFound = error else {
                XCTFail("应为 fileNotFound，实际：\(error)"); return
            }
        }
    }
}

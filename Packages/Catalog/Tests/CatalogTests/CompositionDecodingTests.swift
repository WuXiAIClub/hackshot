import XCTest
@testable import Catalog

final class CompositionDecodingTests: XCTestCase {

    // MARK: - 最小字段解码

    func testDecodeMinimalItem() throws {
        let json = """
        [{
          "id":"fibonacci",
          "name":"斐波那契螺旋",
          "name_en":"Fibonacci Spiral",
          "guide":"compositions/fibonacci_guide.png",
          "photo":"compositions/fibonacci_photo.jpg",
          "thumb":"compositions/fibonacci_thumb.jpg",
          "tips":"line1\\nline2\\nline3"
        }]
        """.data(using: .utf8)!
        let items = try JSONDecoder().decode([Composition].self, from: json)
        XCTAssertEqual(items.count, 1)
        let c = items[0]
        XCTAssertEqual(c.id, "fibonacci")
        XCTAssertEqual(c.displayName(english: false), "斐波那契螺旋")
        XCTAssertEqual(c.displayName(english: true), "Fibonacci Spiral")
        XCTAssertEqual(c.tipLines(), ["line1", "line2", "line3"])
        XCTAssertFalse(c.hasPose)
        XCTAssertNil(c.tipsEn)
    }

    // MARK: - tipsEn 缺失回退中文（SDD §5.3 历史债）

    func testLocalizedTipsFallbacksToChinese() throws {
        let c = Composition(id: "x", name: "示例", nameEn: "Sample",
                            guide: "g", photo: "p", thumb: "t",
                            tips: "中文一\n中文二", tipsEn: nil)
        XCTAssertEqual(c.localizedTips(english: false), "中文一\n中文二")
        XCTAssertEqual(c.localizedTips(english: true), "中文一\n中文二", "tipsEn 缺失时回退到中文")
    }

    func testLocalizedTipsUsesEnglishWhenAvailable() throws {
        let c = Composition(id: "x", name: "示例", nameEn: "Sample",
                            guide: "g", photo: "p", thumb: "t",
                            tips: "中文", tipsEn: "english tip")
        XCTAssertEqual(c.localizedTips(english: true), "english tip")
    }

    // MARK: - nameEn 缺失回退

    func testDisplayNameFallbackWhenEnglishMissing() throws {
        let c = Composition(id: "x", name: "中文名", nameEn: "",
                            guide: "g", photo: "p", thumb: "t", tips: "")
        XCTAssertEqual(c.displayName(english: true), "中文名")
    }

    // MARK: - pose / poses 可选字段

    func testDecodeWithPoseVariants() throws {
        let json = """
        [{
          "id":"x","name":"a","name_en":"b",
          "guide":"g","photo":"p","thumb":"t","tips":"",
          "poses":[{"id":"v1","pose":"stand"},{"id":"v2","pose":"sit"}]
        }]
        """.data(using: .utf8)!
        let items = try JSONDecoder().decode([Composition].self, from: json)
        XCTAssertTrue(items[0].hasPose)
        XCTAssertEqual(items[0].defaultPose, "stand")
        XCTAssertEqual(items[0].poses?.count, 2)
    }

    // MARK: - 资源名提取

    func testResourceNameExtraction() {
        let c = Composition(id: "x", name: "n", nameEn: "n",
                            guide: "compositions/x_guide.png",
                            photo: "compositions/x_photo.jpg",
                            thumb: "compositions/x_thumb.jpg",
                            tips: "")
        XCTAssertEqual(c.guideResourceName, "x_guide.png")
        XCTAssertEqual(c.photoResourceName, "x_photo.jpg")
        XCTAssertEqual(c.thumbResourceName, "x_thumb.jpg")
    }
}

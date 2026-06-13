import XCTest
import Catalog
@testable import PoseAI

final class CompositionAdvisorTests: XCTestCase {
    func testAdvisorReturnsTipLines() {
        let c = Composition(id: "x", name: "n", nameEn: "n",
                            guide: "g", photo: "p", thumb: "t",
                            tips: "line1\nline2\nline3")
        let advisor = CompositionAdvisor()
        let lines = advisor.advise(for: c)
        XCTAssertEqual(lines, ["line1", "line2", "line3"])
    }

    func testDetectorReturnsEmptyInStub() async {
        let d = PoseDetector()
        let obs = await d.detect()
        XCTAssertTrue(obs.isEmpty, "MVP stub 必须返回空")
    }
}

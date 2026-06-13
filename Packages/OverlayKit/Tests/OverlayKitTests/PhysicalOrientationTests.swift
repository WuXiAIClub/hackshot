import XCTest
@testable import OverlayKit

/// PhysicalOrientation 单测：保证 textRotation 角度 + isLandscape 语义
/// Matches `_textTurns` semantics (portrait=0, left=-0.25 turn, right=0.25 turn).
final class PhysicalOrientationTests: XCTestCase {

    func test_textRotation_portrait_isZero() {
        XCTAssertEqual(PhysicalOrientation.portrait.textRotation.degrees, 0, accuracy: 0.0001)
    }

    func test_textRotation_landscapeLeft_isMinus90() {
        XCTAssertEqual(PhysicalOrientation.landscapeLeft.textRotation.degrees, -90, accuracy: 0.0001)
    }

    func test_textRotation_landscapeRight_isPlus90() {
        XCTAssertEqual(PhysicalOrientation.landscapeRight.textRotation.degrees, 90, accuracy: 0.0001)
    }

    func test_isLandscape_portraitFalse() {
        XCTAssertFalse(PhysicalOrientation.portrait.isLandscape)
    }

    func test_isLandscape_landscapeLeftTrue() {
        XCTAssertTrue(PhysicalOrientation.landscapeLeft.isLandscape)
    }

    func test_isLandscape_landscapeRightTrue() {
        XCTAssertTrue(PhysicalOrientation.landscapeRight.isLandscape)
    }

    func test_equatable_sameCasesEqual() {
        XCTAssertEqual(PhysicalOrientation.landscapeLeft, PhysicalOrientation.landscapeLeft)
        XCTAssertNotEqual(PhysicalOrientation.landscapeLeft, PhysicalOrientation.landscapeRight)
    }
}

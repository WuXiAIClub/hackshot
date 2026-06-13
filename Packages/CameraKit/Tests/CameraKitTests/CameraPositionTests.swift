import XCTest
import AVFoundation
@testable import CameraKit

/// `CameraFlashMode` was removed in Issue #4 (camera-bar-cleanup);
/// the prior `testFlashCycle` / `testFlashAVMapping` cases were dropped.
/// Only the position-mapping test is preserved here.
final class CameraPositionTests: XCTestCase {
    func testPositionMapping() {
        XCTAssertEqual(CameraPosition.back.av,  AVCaptureDevice.Position.back)
        XCTAssertEqual(CameraPosition.front.av, AVCaptureDevice.Position.front)
    }
}

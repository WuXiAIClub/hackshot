import XCTest
import UIKit
import Catalog
import CameraKit
import OverlayKit
import PoseAI
@testable import Hackshot

final class HackshotSmokeTests: XCTestCase {

    func testAppCompilesAndLinksAllModules() {
        // 仅校验四个 local package 链接通过 + 主屏类型可见
        _ = Composition(id: "x", name: "n", nameEn: "n",
                        guide: "g", photo: "p", thumb: "t", tips: "")
        _ = CameraController()
        _ = CompositionAdvisor()
        XCTAssertTrue(true)
    }

    @MainActor
    func testViewModelInitialState() {
        let vm = CameraViewModel()
        XCTAssertNil(vm.selectedComposition)
        XCTAssertNil(vm.userImage)
        XCTAssertNil(vm.selectedPoseVariantId)
        XCTAssertFalse(vm.compositionPickerVisible)
    }

    /// Contract: `clearAll()` clears every overlay in one shot.
    @MainActor
    func testClearAllResetsAllOverlayState() {
        let vm = CameraViewModel()
        vm.selectedComposition = Composition(
            id: "x", name: "n", nameEn: "n",
            guide: "g", photo: "p", thumb: "t", tips: ""
        )
        vm.selectedPoseVariantId = "variant-1"
        vm.userImage = UIImage()

        vm.clearAll()

        XCTAssertNil(vm.selectedComposition)
        XCTAssertNil(vm.selectedPoseVariantId)
        XCTAssertNil(vm.userImage)
    }
}

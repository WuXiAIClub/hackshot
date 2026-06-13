import Foundation
import CoreMotion
import Combine
import OverlayKit

/// 加速计判向：把 `CMAccelerometerData` → `PhysicalOrientation`。
/// Threshold: `|x| > |y| && |x| > 5` → landscape; otherwise portrait.
/// 200ms 采样间隔，避免抖动。
@MainActor
final class OrientationManager: ObservableObject {
    @Published private(set) var orientation: PhysicalOrientation = .portrait

    private let motion = CMMotionManager()
    private let queue = OperationQueue()

    init() {
        queue.name = "com.miaoshot.hack.motion"
        queue.qualityOfService = .userInitiated
    }

    func start() {
        guard motion.isAccelerometerAvailable, !motion.isAccelerometerActive else { return }
        motion.accelerometerUpdateInterval = 0.2
        motion.startAccelerometerUpdates(to: queue) { [weak self] data, _ in
            guard let self, let data else { return }
            let x = data.acceleration.x
            let y = data.acceleration.y
            let next: PhysicalOrientation
            if abs(x) > abs(y), abs(x) > 0.5 {
                // CoreMotion gravity ~ ±1.0；Flutter sensors_plus 给的是 m/s²（±9.8），阈值 5。
                // 我们换算后等效阈值 ~0.5g。
                next = x > 0 ? .landscapeRight : .landscapeLeft
            } else {
                next = .portrait
            }
            Task { @MainActor in
                if next != self.orientation {
                    self.orientation = next
                }
            }
        }
    }

    func stop() {
        if motion.isAccelerometerActive {
            motion.stopAccelerometerUpdates()
        }
    }

    deinit {
        if motion.isAccelerometerActive {
            motion.stopAccelerometerUpdates()
        }
    }
}

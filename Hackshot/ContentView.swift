import SwiftUI

/// 根视图。MVP 只有一屏 = CameraView。
struct ContentView: View {
    var body: some View {
        CameraView()
    }
}

#Preview {
    ContentView()
}

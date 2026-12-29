import ReplayKit
import SwiftUI

/// Butang sistem Apple. iOS mewajibkan pengguna sendiri menekan "Start Broadcast".
struct BroadcastButton: UIViewRepresentable {
    func makeUIView(context: Context) -> RPSystemBroadcastPickerView {
        let picker = RPSystemBroadcastPickerView(frame: CGRect(x: 0, y: 0, width: 88, height: 88))
        picker.preferredExtension = Self.extensionID
        picker.showsMicrophoneButton = false
        if let button = picker.subviews.compactMap({ $0 as? UIButton }).first {
            button.imageView?.tintColor = .white
            button.accessibilityLabel = "Mula atau henti share skrin"
        }
        return picker
    }

    func updateUIView(_ view: RPSystemBroadcastPickerView, context: Context) {}

    // Sideloadly menukar bundle ID, jadi baca ID sebenar semasa app berjalan.
    private static let extensionID: String? = {
        guard let folder = Bundle.main.builtInPlugInsURL,
              let items = try? FileManager.default.contentsOfDirectory(
                at: folder, includingPropertiesForKeys: nil) else { return nil }
        return items.first { $0.pathExtension == "appex" }.flatMap { Bundle(url: $0)?.bundleIdentifier }
    }()
}

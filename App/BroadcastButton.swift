import ReplayKit
import SwiftUI

/// Butang sistem Apple. iOS mewajibkan pengguna sendiri menekan "Start Broadcast".
struct BroadcastButton: UIViewRepresentable {
    func makeUIView(context: Context) -> PickerView {
        let picker = PickerView(frame: CGRect(x: 0, y: 0, width: 88, height: 88))
        picker.preferredExtension = Self.extensionID
        picker.showsMicrophoneButton = false
        if let button = picker.subviews.compactMap({ $0 as? UIButton }).first {
            // Ikon Apple tidak konsisten antara versi iOS; ContentView melukis ikon sendiri.
            button.imageView?.tintColor = .clear
            button.accessibilityLabel = "Mula atau henti share skrin"
        }
        return picker
    }

    func updateUIView(_ view: PickerView, context: Context) {}

    // Sideloadly menukar bundle ID, jadi baca ID sebenar semasa app berjalan.
    private static let extensionID: String? = {
        guard let folder = Bundle.main.builtInPlugInsURL,
              let items = try? FileManager.default.contentsOfDirectory(
                at: folder, includingPropertiesForKeys: nil) else { return nil }
        return items.first { $0.pathExtension == "appex" }.flatMap { Bundle(url: $0)?.bundleIdentifier }
    }()
}

/// Butang asal lebih kecil dan tidak di tengah; penuhkan supaya seluruh bulatan boleh ditekan.
final class PickerView: RPSystemBroadcastPickerView {
    override func layoutSubviews() {
        super.layoutSubviews()
        subviews.compactMap { $0 as? UIButton }.forEach { $0.frame = bounds }
    }
}
